#!/usr/bin/env bash
# Records what a fresh `campc` produces for a fixed corpus and compares two such records.
#
# usage:
#   tools/compare-outputs.sh record  [options]            write a manifest for the compiler under test
#   tools/compare-outputs.sh compare BASELINE [options]   record again, then list every input whose record differs
#   tools/compare-outputs.sh list    [options]            print the input ids and exit
# options:
#   --campc PATH     the compiler under test (default: the installed release, bin/campc, which finds lib/std/std.wir beside
#                    its bin directory; a Debug compiler with its campc.ini is found the same way. A compiler that cannot
#                    find its library gets CAMP_HOME set to a scratch root, tmp/compare-outputs/home)
#   --out DIR        where manifests live (default: tmp/compare-outputs/outputs)
#   --tag NAME       manifest directory name (default: the short commit hash, plus `-dirty` with tracked changes)
#   --only TEXT      only the inputs whose id contains TEXT (repeatable)
#   --jobs N         compiles in parallel (default: the CPU count)
#   --timeout SEC    per compiler command (default 900)
#   --new DIR        compare: compare BASELINE with the existing manifest DIR instead of recording a new one
#   --max-diff N     compare: diagnostic diff lines shown per step (default 12)
#   --with-modules   also build the compiler and Waystone modules (module-*), which the default corpus excludes
#
# The corpus is compile only; nothing is executed. Each input is compiled with the compiler's own commands and its
# record holds, per step: the exit status, a hash of stdout, the complete stderr (the diagnostics, in order) and a hash
# of every file the step writes. Inputs:
#   golden-*   every active camp-testsuite golden, a standalone source, a project root or a cross-module folder (built
#              through its source references), built as the testsuite builds it (no standard library, the harness's
#              global flags): steps build, parse, analyze, metadata
#   std-lib    the standard library with its tests: build, test --list, metadata
#   ext-*      the three Ext packages with their tests: build, test --list, metadata
#   probe-*    the tools/probe-limits.sh shapes at the language limits and one past them: build
# Each input is compiled in its own fixed directory under tmp/compare-outputs/cmpwork, so no output depends on a temporary
# name. A manifest is repeatable: two records at one commit are identical (see tools/README.md for the one
# normalization applied, absolute repository and install-root paths in diagnostic text).
#
# The exit status is 0 for record and for a compare with no difference, 1 when compare finds a difference, 2 on misuse.
set -u
if [ $# -lt 1 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then sed -n '2,34p' "$0" | sed 's/^# \{0,1\}//'; exit 2; fi
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
PY=python3; command -v python3 > /dev/null 2>&1 || PY=python
exec "$PY" -I - "$repo_root" "$@" <<'PYEOF'
import difflib, hashlib, json, os, re, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor

repo = sys.argv[1]
args = sys.argv[2:]
mode = args[0]
if mode not in ('record', 'compare', 'list'): sys.exit('unknown mode ' + mode)
args = args[1:]
baseline = None
if mode == 'compare':
    if not args or args[0].startswith('--'): sys.exit('compare needs a baseline manifest directory')
    baseline, args = args[0], args[1:]
with_modules = False
scratch = os.path.join(repo, 'tmp', 'compare-outputs')
campc, out_root, tag, only, jobs, timeout, new_dir, max_diff = '', os.path.join(scratch, 'outputs'), '', [], os.cpu_count() or 4, 900, '', 12
i = 0
while i < len(args):
    a = args[i]
    if a == '--campc': campc = args[i + 1]; i += 2
    elif a == '--out': out_root = os.path.abspath(args[i + 1]); i += 2
    elif a == '--tag': tag = args[i + 1]; i += 2
    elif a == '--only': only.append(args[i + 1]); i += 2
    elif a == '--jobs': jobs = int(args[i + 1]); i += 2
    elif a == '--timeout': timeout = int(args[i + 1]); i += 2
    elif a == '--new': new_dir = os.path.abspath(args[i + 1]); i += 2
    elif a == '--with-modules': with_modules = True; i += 1
    elif a == '--max-diff': max_diff = int(args[i + 1]); i += 2
    else: sys.exit('unknown option ' + a)

def git(*a):
    return subprocess.run(['git', '-C', repo] + list(a), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True).stdout.strip()

if not campc:
    for exe in ('campc', 'campc.exe'):
        cand = os.path.join(repo, 'bin', exe)
        if not campc and os.path.exists(cand): campc = cand
if not campc:
    for name in ('clang-macos-x64_RELEASE', 'clang-linux-x64_RELEASE', 'msvc-windows-x64_RELEASE'):
        for exe in ('campc', 'campc.exe'):
            cand = os.path.join(repo, 'projects', 'camp-compiler', 'bin', name, exe)
            if not campc and os.path.exists(cand): campc = cand
    if not campc:
        import glob
        found = sorted(glob.glob(os.path.join(repo, 'projects', 'camp-compiler', 'bin', '*_RELEASE', 'campc*')))
        found = [f for f in found if not f.endswith('.json')]
        if found: campc = found[0]
if mode != 'list' and (not campc or not os.path.exists(campc)): sys.exit('campc not found: ' + campc)
if campc: campc = os.path.abspath(campc)

goldens = os.path.join(repo, 'projects', 'camp-compiler', 'modules', 'camp-testsuite', 'goldens')
work_root = os.path.join(scratch, 'cmpwork')
home = os.path.join(scratch, 'home')
# A compiler that finds its own library (an installation beside its bin directory, or a campc.ini beside it) needs no
# CAMP_HOME and no scratch root.
def finds_own_library():
    folder = os.path.dirname(campc)
    return (os.path.exists(os.path.join(folder, 'campc.ini'))
            or os.path.exists(os.path.join(folder, '..', 'lib', 'std', 'std.wir')))
own_library = bool(campc) and finds_own_library()
FLAGS = ['-d %s\n--configure %s' % (value, value)
	for value in ('TEST_TRUE=true', 'TEST_TRUE_2=true', 'TEST_FALSE=false', 'TEST_FALSE_2=false')]

def read(path):
    with open(path, encoding='utf-8', errors='replace', newline='') as f: return f.read()

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='\n') as f: f.write(text)

# ---------------------------------------------------------------- the corpus
# An input is (id, kind, setup, steps). setup(work_dir) prepares the files and returns the cwd and the build file
# (or source) name; steps are (name, argv-builder) pairs.
def header(path):
    with open(path, encoding='utf-8', errors='replace') as f: return f.readline().strip()

def golden_inputs():
    items = []
    for group in sorted(os.listdir(goldens)):
        gdir = os.path.join(goldens, group)
        if not os.path.isdir(gdir): continue
        for name in sorted(os.listdir(gdir)):
            path = os.path.join(gdir, name)
            if '.skip.' in name: continue
            if name.endswith('.camp'):
                first = header(path)
                if not first.startswith('//!expected'): continue
                items.append(('golden-' + name[:-5], 'standalone', {'group': group, 'file': name, 'mode': first[len('//!expected'):].strip()}))
            elif name.endswith('.campbuild'):
                first = header(path)
                if not first.startswith('# //!expected'): continue
                items.append(('golden-' + name[:-10], 'project', {'group': group, 'file': name, 'mode': first[len('# //!expected'):].strip()}))
            elif '.' not in name and name != 'bin' and os.path.isdir(path):
                # A folder without a dot is a cross-module golden, as the testsuite harness reads it: the root build file
                # inside it is named like the folder. It is built here through its source references only (the harness
                # also runs it once more against compiled references).
                root = os.path.join(path, name + '.campbuild')
                if not os.path.isfile(root): continue
                first = header(root)
                if not first.startswith('# //!expected'): continue
                items.append(('golden-' + name, 'project', {'group': group, 'file': name + '/' + name + '.campbuild', 'mode': first[len('# //!expected'):].strip()}))
    return items

def probe_inputs():
    # The probe shapes are generated by tools/probe-limits.sh --emit into the work directory first.
    root = os.path.join(work_root, 'probes')
    if os.path.isdir(root): shutil.rmtree(root)
    os.makedirs(root)
    r = subprocess.run([os.environ.get('BASH') or shutil.which('bash') or 'bash', os.path.join(repo, 'tools', 'probe-limits.sh'), 'unused', 'native', '--emit', root],
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode != 0: sys.exit('probe-limits.sh --emit failed:\n' + r.stdout)
    return [('probe-' + n, 'probe', {'dir': os.path.join(root, n)}) for n in sorted(os.listdir(root))]

def library_inputs():
    items = [('std-lib', 'library', {'build': 'projects/std-lib/std-lib.campbuild'})]
    for ext in ('ext-ansiterm', 'ext-argparser', 'ext-json'):
        items.append((ext, 'library', {'build': 'projects/%s/%s.campbuild' % (ext, ext)}))
    return items

def module_inputs():
    # beta's own compiler and Waystone modules, built as a consumer would (from the repository root). The beta compiler
    # does not accept all of them yet; a rejection is recorded like any other result.
    import glob
    items = []
    for build in sorted(glob.glob(os.path.join(repo, 'projects', '*', 'modules', '*', '*.campbuild'))):
        name = os.path.basename(build)[:-len('.campbuild')]
        items.append(('module-' + name, 'module', {'build': os.path.relpath(build, repo).replace(os.sep, '/')}))
    return items

def corpus():
    items = golden_inputs() + library_inputs() + (module_inputs() if with_modules else []) + probe_inputs()
    if only: items = [it for it in items if any(t in it[0] for t in only)]
    return items

# ---------------------------------------------------------------- running one input
def sha(data):
    return hashlib.sha256(data).hexdigest()[:16]

def normalize(text):
    # Absolute paths of the repository and of the install root are machine specific; nothing else is rewritten.
    for path, label in ((home, '<home>'), (repo, '<repo>'), (os.path.realpath(home), '<home>'), (os.path.realpath(repo), '<repo>')):
        text = text.replace(path, label)
    # The progress lines of a build of several projects begin with the wall-clock time and end with the duration.
    text = re.sub(r'(?m)^\d\d:\d\d:\d\d ', '<time> ', text)
    text = re.sub(r'(?m)^(<time> (?:done in|failed after) )[0-9.]+s$', r'\g<1><seconds>s', text)
    return text.replace('\r\n', '\n')

# The fields of a WIR image that name the compiler binary and the build, and nothing else. Each is listed once here; a
# compiler that differs only in these still produces the same behaviour, so they are zeroed before the file is hashed.
EXCLUDED_WIR_FIELDS = (
    'container header content hash (bytes 60-91)',
    'metadata module row: build_fingerprint text',
    'build record: compile digest and full-input digest (CBR1 bytes 4-67)',
    'build record: checksum (CBR1 bytes 160-191)',
)

def u32(b, o): return int.from_bytes(b[o:o + 4], 'little')
def u64(b, o): return int.from_bytes(b[o:o + 8], 'little')

def normalize_wir(data):
    # Zeroes exactly EXCLUDED_WIR_FIELDS. A file that is not a well-formed WIR image is returned unchanged.
    if data[:8] != b'WSTN\r\n\x1a\n' or len(data) < 96: return data
    b = bytearray(data)
    try:
        b[60:92] = bytes(32)
        directory = u64(b, 28)
        for i in range(u32(b, 36)):
            e = directory + i * 40
            kind, off, size = u32(b, e), u64(b, e + 8), u64(b, e + 16)
            if kind == 35 and size >= 192:
                b[off + 4:off + 68] = bytes(64)
                b[off + 160:off + 192] = bytes(32)
            elif kind == 27:
                tables, table_dir, string_dir, heap = u32(b, off + 16), u32(b, off + 36), u32(b, off + 48), u32(b, off + 52)
                for t in range(tables):
                    d = off + table_dir + t * 64
                    if u32(b, d) != 0x1001 or u32(b, d + 20) < 1 or u32(b, d + 24) < 56: continue   # the module table, schema 1.6
                    sid = u32(b, off + u32(b, d + 44) + 52)
                    if sid == 0: continue
                    start, length = u32(b, off + string_dir + (sid - 1) * 8), u32(b, off + string_dir + (sid - 1) * 8 + 4)
                    b[off + heap + start:off + heap + start + length] = b'0' * length
    except (IndexError, ValueError):
        return data
    return bytes(b)

def run_step(argv, cwd, outputs, env):
    for f in outputs:
        if os.path.exists(os.path.join(cwd, f)): os.remove(os.path.join(cwd, f))
    try:
        done = subprocess.run([campc] + argv, cwd=cwd, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, timeout=timeout)
        rc, out, err = done.returncode, done.stdout, done.stderr
    except subprocess.TimeoutExpired:
        rc, out, err = 'timeout', b'', b''
    files = {}
    for f in outputs:
        p = os.path.join(cwd, f)
        if os.path.exists(p):
            label = os.path.basename(f) if os.path.isabs(f) else f
            with open(p, 'rb') as fh: files[label] = sha(normalize_wir(fh.read()))
    text = normalize(err.decode('utf-8', 'replace'))
    return {'rc': rc, 'stdout': sha(out) if out else '', 'stderr': sha(text.encode()) if text else '', 'files': files}, text

def prepare(item, work):
    id_, kind, info = item
    if os.path.isdir(work): shutil.rmtree(work)
    os.makedirs(work)
    if kind == 'standalone':
        shutil.copy(os.path.join(goldens, info['group'], info['file']), os.path.join(work, info['file']))
        # Like the testsuite harness: one source, no standard library, the global flags. The source keeps its own name.
        write(os.path.join(work, 'g.campbuild'), '--artifact exec\n--name golden\n--nostdlib\n' + '\n'.join(FLAGS) + '\n' + info['file'] + '\n')
        return work, 'g.campbuild', info['file']
    if kind == 'project':
        # A project golden runs from a copy of its group folder: every build file opts out of the standard library, and
        # the root gets the global flags (as the harness adds them to the root's text).
        shutil.copytree(os.path.join(goldens, info['group']), work, dirs_exist_ok=True)
        for folder, dirs, names in os.walk(work):
            dirs.sort()
            for n in sorted(names):
                if not n.endswith('.campbuild'): continue
                f = os.path.relpath(os.path.join(folder, n), work).replace(os.sep, '/')
                text = read(os.path.join(work, f))
                if not text.endswith('\n'): text += '\n'
                text += '--nostdlib\n'
                if f == info['file']: text += '\n'.join(FLAGS) + '\n'
                write(os.path.join(work, f), text)
        return work, info['file'], None
    if kind == 'probe':
        shutil.copytree(info['dir'], work, dirs_exist_ok=True)
        return work, 'probe.campbuild', None
    if kind in ('library', 'module'):
        return repo, info['build'], None   # built from the repository root; the output goes to the work directory
    raise ValueError(kind)

def steps_for(item, build, source, outdir):
    id_, kind, info = item
    if kind == 'module':
        return [('build', ['build', build, '--quiet', '-o', os.path.join(outdir, 'out.wir')], [os.path.join(outdir, 'out.wir')])]
    if kind == 'library':
        return [('build', ['build', build, '--quiet', '-o', os.path.join(outdir, 'out.wir')], [os.path.join(outdir, 'out.wir')]),
                ('test-list', ['test', build, '--list'], []),
                ('metadata', ['metadata', 'json', build], []),
                ('metadata-camp', ['metadata', 'camp', build], [])]
    steps = [('build', ['build', build, '--quiet', '-o', 'out.wir'], ['out.wir'])]
    if kind in ('standalone', 'project'):
        steps += [('parse', ['parse', build, '--result-format', 'json', '--diagnostics'], []),
                  ('metadata', ['metadata', 'json', build], []),
                  ('metadata-camp', ['metadata', 'camp', build], []),
                  ('metadata-camp-export', ['metadata', 'camp', build, '--visibility', 'export'], [])]
    if kind == 'standalone':
        steps += [('analyze', ['analyze', source, '--result-format', 'json'], []),
                  ('metadata-emit', ['metadata', 'emit', source, '--output', 'meta.wir'], ['meta.wir'])]
    return steps

def process(item):
    id_, kind, info = item
    work = os.path.join(work_root, id_)
    cwd, build, source = prepare(item, work)
    steps = steps_for(item, build, source, work)
    env = dict(os.environ)
    if own_library: env.pop('CAMP_HOME', None)
    else: env['CAMP_HOME'] = home
    # The compiler's commit is part of a build fingerprint, so two commits would differ in every image; a record names
    # one identity for every compiler it compares.
    env['CAMP_COMPILER_IDENTITY'] = 'compare-outputs'
    for k in ('CAMP_BOOTSTRAP_TOOL', 'CAMP_TEST_KIND'): env.pop(k, None)
    record, texts = {'kind': kind, 'steps': {}}, {}
    for name, argv, outputs in steps:
        rec, text = run_step(argv, cwd, outputs, env)
        record['steps'][name] = rec
        if text: texts[name] = text
    if kind in ('library', 'module'): shutil.rmtree(work, ignore_errors=True)
    return id_, record, texts

# ---------------------------------------------------------------- record
def record_manifest(directory):
    items = corpus()
    if mode == 'list':
        for it in items: print(it[0])
        return None
    if not own_library:
        os.makedirs(os.path.join(home, 'lib'), exist_ok=True)
        link = os.path.join(home, 'lib', 'std')
        if not os.path.islink(link): os.symlink(os.path.join(repo, 'projects', 'std-lib'), link)
    if os.path.isdir(directory): shutil.rmtree(directory)
    os.makedirs(os.path.join(directory, 'diag'))
    start = time.time()
    manifest = {}
    done_count = 0
    # The two slow library inputs start first so that they overlap the many small goldens.
    ordered = sorted(items, key=lambda it: 0 if it[1] in ('library', 'module') else 1)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        for id_, record, texts in pool.map(process, ordered):
            manifest[id_] = record
            for name, text in texts.items():
                write(os.path.join(directory, 'diag', id_, name + '.txt'), text)
            done_count += 1
            if done_count % 200 == 0: print('  %d of %d inputs' % (done_count, len(ordered)), file=sys.stderr, flush=True)
    elapsed = time.time() - start
    with open(os.path.join(directory, 'manifest.json'), 'w', newline='\n') as f:
        json.dump({'format': 1, 'inputs': {k: manifest[k] for k in sorted(manifest)}}, f, indent=1, sort_keys=True)
        f.write('\n')
    version = subprocess.run([campc, '--version'], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    meta = {'campc': campc, 'commit': git('rev-parse', 'HEAD'), 'tree': 'dirty' if git('status', '--porcelain', '--untracked-files=no') else 'clean',
            'excluded_wir_fields': list(EXCLUDED_WIR_FIELDS), 'inputs': len(manifest), 'seconds': round(elapsed, 1), 'jobs': jobs, 'campc_banner': (version.stdout + version.stderr).strip()}
    with open(os.path.join(directory, 'meta.json'), 'w', newline='\n') as f:
        json.dump(meta, f, indent=1, sort_keys=True); f.write('\n')
    print('recorded %d inputs in %.1f s: %s' % (len(manifest), elapsed, directory))
    print('WIR fields excluded from the hashes (compiler and build identity): ' + '; '.join(EXCLUDED_WIR_FIELDS))
    return directory

def default_tag():
    h = git('rev-parse', '--short=8', 'HEAD')
    return h + ('-dirty' if git('status', '--porcelain', '--untracked-files=no') else '')

# ---------------------------------------------------------------- compare
def load(directory):
    with open(os.path.join(directory, 'manifest.json')) as f: return json.load(f)['inputs']

def diff_dirs(base, new):
    a, b = load(base), load(new)
    differing = 0
    for id_ in sorted(set(a) | set(b)):
        if id_ not in a: print('ONLY IN NEW: ' + id_); differing += 1; continue
        if id_ not in b: print('ONLY IN BASELINE: ' + id_); differing += 1; continue
        if a[id_] == b[id_]: continue
        differing += 1
        print('DIFFERS: ' + id_)
        for step in sorted(set(a[id_]['steps']) | set(b[id_]['steps'])):
            sa, sb = a[id_]['steps'].get(step), b[id_]['steps'].get(step)
            if sa == sb: continue
            if sa is None or sb is None: print('  %s: step only in %s' % (step, 'new' if sa is None else 'baseline')); continue
            for key in ('rc', 'stdout', 'files'):
                if sa[key] != sb[key]: print('  %s %s: %s -> %s' % (step, key, sa[key], sb[key]))
            if sa['stderr'] != sb['stderr']:
                print('  %s diagnostics differ:' % step)
                pa, pb = os.path.join(base, 'diag', id_, step + '.txt'), os.path.join(new, 'diag', id_, step + '.txt')
                ta = read(pa).splitlines() if os.path.exists(pa) else []
                tb = read(pb).splitlines() if os.path.exists(pb) else []
                lines = list(difflib.unified_diff(ta, tb, 'baseline', 'new', lineterm='', n=1))
                for line in lines[:max_diff]: print('    ' + line)
                if len(lines) > max_diff: print('    ... %d more diff lines' % (len(lines) - max_diff))
    print('compare: %d inputs in baseline, %d in new, %d differ' % (len(a), len(b), differing))
    return differing

# ---------------------------------------------------------------- main
if mode == 'list':
    corpus_items = corpus()
    for it in corpus_items: print(it[0])
    sys.exit(0)
tag = tag or default_tag()
if mode == 'record':
    record_manifest(os.path.join(out_root, tag))
    sys.exit(0)
base = baseline if os.path.isabs(baseline) or os.path.exists(os.path.join(baseline, 'manifest.json')) else os.path.join(out_root, baseline)
if not os.path.exists(os.path.join(base, 'manifest.json')): sys.exit('no manifest in ' + base)
new = new_dir or record_manifest(os.path.join(out_root, tag + '-compare'))
sys.exit(1 if diff_dirs(base, new) else 0)
PYEOF
