#!/usr/bin/env bash
# Times the beta compiler and the interpreter on shapes that expose superlinear cost (BETA-022).
#
# usage: tools/probe-performance.sh CAMPC [options]
#   CAMPC    the compiler to measure (a path to campc or campc.exe)
# options:
#   --group shapes|nesting|interp|all   shapes: size scaling of one construct (stmts, locals, localuse, funcs, structs,
#                                       cleanups, ctors, accessors, latelocals, ctorfields, constants); nesting: nested calls, parentheses and member calls at depth 4 to 63;
#                                       interp: the interpreter benchmark. Default all.
#   --only TEXT                         only the cases whose name contains TEXT
#   --sizes A,B,C                       shape sizes (default 1000,2000,5000,10000,20000)
#   --depths A,B,C                      nesting depths (default 4,8,12,16,63)
#   --functions A,B,C                   interpreter module sizes in functions (default 10,1000,10000)
#   --timeout SECONDS                   per compiler or program command (default 120); a case that times out stops
#                                       its series, so an exponential case reports a timeout instead of hanging
#   --json FILE                         also write the results as JSON
#   --keep DIR                          keep the generated programs in DIR
#   --list                              print the cases and exit
#
# One line per measurement, tab separated, so a script can compare two runs:
#   RESULT <group> <case> <size> <seconds> <status>
# status is ok, rejected(first error), crash(signal or exit code) or timeout. After each series a line
#   SERIES <group> <case> <exponent> <verdict>
# gives the growth exponent between the first and the last size that compiled (time ~ size ^ exponent): below 1.3 is
# linear, up to 1.7 is mildly superlinear, above that is superlinear. For nesting, `ratio` per depth is the time at a
# depth divided by the time at the previous depth; a case whose time doubles with each extra level shows a ratio of
# 2 ^ (depth step), far above the ratio of the depths themselves.
# The interpreter benchmark builds one module per (functions, position) and runs it (`campc run PROJECT --arg N`) twice
# with different iteration counts; the difference cancels compile, load and bind time. It reports
#   INTERP functions=N position=first|last iterations_per_second=X
# where an iteration is one pass of the same fixed loop body, so the ratio of two runs is the ratio of instructions
# per second. `last/first` shows how the speed depends on the loop function's position in the module.
# Timings are wall clock on a quiet machine; run nothing else beside it. The exit status is 0 unless misused.
set -u
if [ $# -lt 1 ]; then sed -n '2,36p' "$0" | sed 's/^# \{0,1\}//'; exit 2; fi
CAMPC=$1; shift
PY=python3; command -v python3 > /dev/null 2>&1 || PY=python
exec "$PY" -I - "$CAMPC" "$@" <<'PYEOF'
import json, math, os, shutil, subprocess, sys, tempfile, time

campc = sys.argv[1]
if os.path.exists(campc): campc = os.path.abspath(campc)
group, only, timeout, json_out, keep, listing = 'all', '', 120, '', '', False
sizes = [1000, 2000, 5000, 10000, 20000]
depths = [4, 8, 12, 16, 63]
functions = [10, 1000, 10000]
args = sys.argv[2:]
i = 0
while i < len(args):
    a = args[i]
    if a == '--group': group = args[i + 1]; i += 2
    elif a == '--only': only = args[i + 1]; i += 2
    elif a == '--sizes': sizes = [int(x) for x in args[i + 1].split(',')]; i += 2
    elif a == '--depths': depths = [int(x) for x in args[i + 1].split(',')]; i += 2
    elif a == '--functions': functions = [int(x) for x in args[i + 1].split(',')]; i += 2
    elif a == '--timeout': timeout = int(args[i + 1]); i += 2
    elif a == '--json': json_out = args[i + 1]; i += 2
    elif a == '--keep': keep = args[i + 1]; i += 2
    elif a == '--list': listing = True; i += 1
    else: sys.exit('unknown option ' + a)

HEAD = 'extern void __intrinsic_log_i32(int value);\n'
TAIL = '\t__intrinsic_log_i32(r);\n\treturn 0;\n}\n'
MAIN = 'export int main()\n{\n\tint r = 0;\n'

def shape_source(kind, n):
    if kind == 'stmts':    return HEAD + MAIN + ''.join('\tr += 1;\n' for _ in range(n)) + TAIL
    if kind == 'locals':   return HEAD + MAIN + ''.join('\tint a%d = %d;\n' % (k, k) for k in range(n)) + '\tr = a0 + a%d;\n' % (n - 1) + TAIL
    if kind == 'localuse': return HEAD + MAIN + '\tint a0 = 1;\n' + ''.join('\tint a%d = a%d + 1;\n' % (k, k - 1) for k in range(1, n)) + '\tr = a%d;\n' % (n - 1) + TAIL
    if kind == 'funcs':    return HEAD + ''.join('int f%d() { return %d; }\n' % (k, k) for k in range(n)) + MAIN + ''.join('\tr += f%d();\n' % k for k in range(n)) + TAIL
    if kind == 'structs':  return HEAD + ''.join('struct S%d { int v; }\n' % k for k in range(n)) + MAIN + '\tS0 a = default;\n\tr = a.v;\n' + TAIL
    if kind == 'cleanups': return HEAD + 'extern escaped void* malloc(nuint size);\nextern void free(void* ptr);\n' + MAIN + ''.join('\tint[] v%d = new int[1] finally delete;\n' % k for k in range(n)) + TAIL
    # many classes, each with a constructor, and as many bodies that construct one: a body depends on the constructors of
    # the types it constructs only
    if kind == 'ctors':    return HEAD + 'extern escaped void* malloc(nuint size);\nextern void free(void* ptr);\n' + ''.join('class K%d\n{\n\tint v;\n\tK%d(int v) { this.v = v; }\n}\nint use%d()\n{\n\tK%d* k = new K%d(3) finally delete;\n\treturn k.v;\n}\n' % (j, j, j, j, j) for j in range(n)) + MAIN + TAIL
    # many classes with a property, and as many bodies that read and write it
    if kind == 'accessors': return HEAD + ''.join('class K%d\n{\n\tint v;\n\tint getValue() => this.v;\n\tvoid setValue(int input) { this.v = input; }\n}\nint use%d(K%d* k)\n{\n\tk.Value = 3;\n\treturn k.Value;\n}\n' % (j, j, j) for j in range(n)) + MAIN + TAIL
    # n locals declared first and assigned later: each is checked for a read before its assignment
    if kind == 'latelocals': return HEAD + MAIN + ''.join('\tint a%d;\n' % k for k in range(n)) + ''.join('\ta%d = %d;\n' % (k, k) for k in range(n)) + ''.join('\tr += a%d;\n' % k for k in range(n)) + TAIL
    # one struct with n fields whose constructor assigns each through this: each assignment is checked against the fields
    if kind == 'ctorfields': return HEAD + 'struct S\n{\n' + ''.join('\tint f%d;\n' % k for k in range(n)) + '\tS()\n\t{\n' + ''.join('\t\tthis.f%d = %d;\n' % (k, k) for k in range(n)) + '\t}\n}\n' + MAIN + '\tS s = S();\n\tr = s.f0;\n' + TAIL
    # n inline constants, each computed from the one before, and one body that reads the last: every use is evaluated
    if kind == 'constants': return HEAD + 'inline int C0 = 1;\n' + ''.join('inline int C%d = ((C%d + 7) * 3 + (C%d >> 1)) %% 1000;\n' % (k, k - 1, k - 1) for k in range(1, n)) + MAIN + '\tr = C%d;\n' % (n - 1) + TAIL
    raise ValueError(kind)

SHAPES = ['stmts', 'locals', 'localuse', 'funcs', 'structs', 'cleanups', 'ctors', 'accessors', 'latelocals', 'ctorfields', 'constants']

def nesting_source(kind, d):
    prelude = 'int inc(int v) => v + 1;\nstruct Adder\n{\n\tint offset;\n\tint add(int v) => this.offset + v;\n}\n'
    if kind == 'nested-call':   expr = 'inc(' * d + '1' + ')' * d
    elif kind == 'nested-paren': expr = '(' * d + '1' + ')' * d
    elif kind == 'nested-member-call': expr = 's.add(' * d + '0' + ')' * d
    else: raise ValueError(kind)
    return prelude + 'export int main()\n{\n\tAdder s = { 1 };\n\tint result = ' + expr + ';\n\treturn (result & 63) + 20;\n}\n'

NESTING = ['nested-call', 'nested-paren', 'nested-member-call']

# ---- the interpreter benchmark: spin() is the loop; the other functions are filler of the same size
def interp_source(count, position, iterations):
    spin = 'int spin(int n)\n{\n\tint a = 0;\n\tint i = 0;\n\twhile (i < n)\n\t{\n\t\ta = a + i * 3 + 1;\n\t\ti = i + 1;\n\t}\n\treturn a;\n}\n'
    filler = ''.join('int fill%d(int v) { return v + %d; }\n' % (k, k) for k in range(count - 1))
    # Every filler function is called from a bucket function (100 each) that main calls on a branch that never runs
    # (the array element ZERO[0] is 0), so nothing is dropped and no function holds an excessive number of calls.
    fills = count - 1
    buckets = (fills + 99) // 100
    bucket_defs = ''
    for b in range(buckets):
        lo, hi = b * 100, min(fills, b * 100 + 100)
        bucket_defs += 'int bucket%d(int r)\n{\n' % b + ''.join('\tr += fill%d(r);\n' % k for k in range(lo, hi)) + '\treturn r;\n}\n'
    calls = ''.join('\t\tr = bucket%d(r);\n' % b for b in range(buckets))
    # The lowering numbers functions in the order main reaches them, so main calls spin first or last to put the loop
    # function at the start or at the end of the module's function table.
    guarded = '\tif (ZERO[0] < 0)\n\t{\n' + calls + '\t}\n'
    if position == 'first':
        main = 'export int main()\n{\n\tint r = spin(%d);\n' % iterations + guarded + '\treturn r & 63;\n}\n'
    else:
        main = 'export int main()\n{\n\tint r = 0;\n' + guarded + '\tr = spin(%d);\n\treturn r & 63;\n}\n' % iterations
    zero = 'fixed int[1] ZERO = { 0 };\n'
    return zero + (spin + filler + bucket_defs if position == 'first' else filler + bucket_defs + spin) + main

def cases():
    out = []
    if group in ('shapes', 'all'):
        for kind in SHAPES: out.append(('shapes', kind))
    if group in ('nesting', 'all'):
        for kind in NESTING: out.append(('nesting', kind))
    if group in ('interp', 'all'):
        for n in functions:
            for pos in ('first', 'last'): out.append(('interp', 'functions=%d,position=%s' % (n, pos)))
    return [c for c in out if only in c[1]]

if listing:
    for g, name in cases(): print(g, name)
    sys.exit(0)

root = keep if keep else tempfile.mkdtemp(prefix='probe-performance-')
os.makedirs(root, exist_ok=True)
results, series_out = [], []

def run(argv, cwd):
    start = time.perf_counter()
    try:
        done = subprocess.run(argv, cwd=cwd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              timeout=timeout, text=True, errors='replace')
    except subprocess.TimeoutExpired:
        return 'timeout', None, time.perf_counter() - start
    return done.returncode, done.stdout, time.perf_counter() - start

def classify(rc, text):
    if rc == 'timeout': return 'timeout'
    if isinstance(rc, int) and (rc < 0 or rc > 127): return 'crash(%s)' % (('signal %d' % -rc) if rc < 0 else ('exit %d' % rc))
    if rc == 0: return 'ok'
    errors = [l.strip() for l in (text or '').splitlines() if 'error' in l.lower()]
    return 'rejected(%s)' % (errors[0][:100] if errors else 'exit %s' % rc)

def emit(group_, name, size, seconds, status):
    results.append({'group': group_, 'case': name, 'size': size, 'seconds': round(seconds, 3), 'status': status})
    print('RESULT\t%s\t%s\t%s\t%.3f\t%s' % (group_, name, size, seconds, status), flush=True)

def compile_case(directory, source):
    os.makedirs(directory, exist_ok=True)
    with open(os.path.join(directory, 'main.camp'), 'w', newline='\n') as f: f.write(source)
    with open(os.path.join(directory, 'probe.campbuild'), 'w', newline='\n') as f:
        f.write('--artifact exec\n--name probe\n--nostdlib\nmain.camp\n')
    rc, text, seconds = run([campc, 'build', 'probe.campbuild', '-o', 'probe.wir'], directory)
    return rc, text, seconds

def startup_seconds():
    best = None
    for _ in range(3):
        rc, text, seconds = compile_case(os.path.join(root, 'startup'), 'export int main()\n{\n\treturn 0;\n}\n')
        best = seconds if best is None else min(best, seconds)
    return best

def series(group_, name, points, make):
    """points: the sizes; make(size) -> source. Stops the series at the first case that does not compile."""
    times = []
    for size in points:
        rc, text, seconds = compile_case(os.path.join(root, group_, name, str(size)), make(size))
        if group_ == 'nesting' and rc == 0:
            # these compile in milliseconds, so keep the best of three to damp scheduling noise
            for _ in range(2):
                seconds = min(seconds, compile_case(os.path.join(root, group_, name, str(size)), make(size))[2])
        status = classify(rc, text)
        emit(group_, name, size, seconds, status)
        if status != 'ok': break
        times.append((size, seconds))
    if len(times) >= 2:
        (n0, t0), (n1, t1) = times[0], times[-1]
        t0 = max(t0, 0.01)
        exponent = math.log(t1 / t0) / math.log(n1 / n0)
        verdict = 'linear' if exponent < 1.3 else ('mildly superlinear' if exponent < 1.7 else 'superlinear')
        line = 'SERIES\t%s\t%s\t%.2f\t%s' % (group_, name, exponent, verdict)
        series_out.append({'group': group_, 'case': name, 'exponent': round(exponent, 2), 'verdict': verdict})
        print(line, flush=True)
        if group_ == 'nesting':
            # Process start-up is a fixed cost: the ratio uses the time above an empty program's compile.
            floor = startup_seconds()
            for (da, ta), (db, tb) in zip(times, times[1:]):
                above_a, above_b = ta - floor, tb - floor
                # below about 10 ms above the start-up cost, a ratio only measures noise
                value = '%.2f' % (above_b / above_a) if above_a >= 0.010 and above_b > 0 else 'n/a (under 10 ms above start-up)'
                print('RATIO\t%s\t%s\tdepth %d->%d\t%s' % (group_, name, da, db, value), flush=True)

for g, name in cases():
    # cleanups hits a fixed table far below the other shapes' sizes, so its series starts small and shows where it stops
    if g == 'shapes': series(g, name, [16, 31, 32, 33, 64, 100] + sizes if name == 'cleanups' else sizes, lambda n, k=name: shape_source(k, n))
    elif g == 'nesting': series(g, name, depths, lambda d, k=name: nesting_source(k, d))

# ---- interpreter
def build_interp(count, position, iterations, tag):
    directory = os.path.join(root, 'interp', 'functions=%d,position=%s,%s' % (count, position, tag))
    rc, text, seconds = compile_case(directory, interp_source(count, position, iterations))
    return directory, classify(rc, text), seconds

def time_run(directory, repeats=3):
    best = None
    for _ in range(repeats):
        rc, text, t = run([campc, 'run', 'probe.wir'], directory)
        # main returns a small checksum, so any exit status from 0 to 127 is a normal end
        if not isinstance(rc, int) or rc < 0 or rc > 127: return None
        best = t if best is None else min(best, t)
    return best

calibrated_n = 0

def calibrate():
    """The iteration count that makes a small module run for about 2.5 seconds."""
    n = 200000
    while n < 800000000:
        directory, status, _ = build_interp(10, 'first', n, 'calibrate')
        t = time_run(directory) if status == 'ok' else None
        if t is None: sys.exit('interpreter calibration failed')
        if t >= 2.5: return n
        n *= 4
    return n

def interp_rate(count, position):
    # Start from the calibrated count; a module that runs slowly (the loop far down the function table) gets a smaller
    # count so that a run stays near 6 seconds, and the rate is still the work done per second of the difference.
    n = calibrated_n
    for attempt in range(4):
        directory, status, seconds = build_interp(count, position, n, str(n))
        emit('interp', 'build functions=%d position=%s iterations=%d' % (count, position, n), count, seconds, status)
        if status != 'ok': return None
        built = n
        t = time_run(directory, 1)
        if t is None:
            n = max(2000, n // 16)   # timed out (or failed): try far less work
            continue
        if t <= 12: break
        n = max(2000, int(n * 6 / t))
    else:
        return None   # even the smallest count did not finish
    n = built
    times = [time_run(directory, 3)]
    directory, status, seconds = build_interp(count, position, n // 4, str(n // 4))
    emit('interp', 'build functions=%d position=%s iterations=%d' % (count, position, n // 4), count, seconds, status)
    if status != 'ok': return None
    times.append(time_run(directory, 3))
    if None in times or times[0] <= times[1]: return None
    return (n - n // 4) / (times[0] - times[1]), n

if group in ('interp', 'all') and any(g == 'interp' for g, _ in cases()):
    calibrated_n = calibrate()
    rates = {}
    for count in functions:
        for position in ('first', 'last'):
            if only and only not in 'functions=%d,position=%s' % (count, position): continue
            got = interp_rate(count, position)
            if got is None:
                print('INTERP functions=%d position=%s iterations_per_second=unavailable' % (count, position), flush=True)
            else:
                rates[(count, position)] = got[0]
                print('INTERP functions=%d position=%s iterations_per_second=%.0f (iterations=%d)' % (count, position, got[0], got[1]), flush=True)
                results.append({'group': 'interp', 'case': 'rate', 'functions': count, 'position': position, 'iterations_per_second': round(got[0])})
        if (count, 'first') in rates and (count, 'last') in rates:
            ratio = rates[(count, 'last')] / rates[(count, 'first')]
            print('INTERP functions=%d last/first=%.3f' % (count, ratio), flush=True)
            series_out.append({'group': 'interp', 'functions': count, 'last_over_first': round(ratio, 3)})

if json_out:
    with open(json_out, 'w', newline='\n') as f:
        json.dump({'campc': campc, 'results': results, 'series': series_out}, f, indent=1)
        f.write('\n')
if not keep: shutil.rmtree(root, ignore_errors=True)
PYEOF
