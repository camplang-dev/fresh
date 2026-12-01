#!/usr/bin/env bash
# Probes the language limits of a Camp compiler (steering-24 for tix 3ea6).
#
# usage: tools/probe-limits.sh CAMPC STACK [options]
#   CAMPC    the compiler to probe (a path to campc or campc.exe)
#   STACK    the stack size in KB for the compiler process (ulimit -s), or `native` to leave the stack alone.
#            Use `native` on Windows, where the main thread stack is 1 MiB and ulimit does nothing.
# options:
#   --group limits|stress|all   limits (default): every limit at its maximum, the combined probes and the
#                               one-past-the-limit probes; stress: 20,000-link chain probes; all: both
#   --only TEXT                 run only the probes whose name contains TEXT
#   --n NAME=COUNT              override one probe's size (repeatable), for example --n expr-call=40
#   --stress-n COUNT            size of the stress probes (default 20000)
#   --timeout SECONDS           per probe (default 300)
#   --keep DIR                  keep the generated probes in DIR (default: temporary runs under tmp/probe-limits)
#   --list                      print the probe names and sizes and exit
#   --emit DIR                  write every selected probe (DIR/NAME/main.camp and probe.campbuild) without running
#                               anything, and exit; tools/compare-outputs.sh compiles these
#
# Every probe is one Camp source whose `main` returns a value that is right only if the whole construct was
# compiled. The probe is run with `CAMPC run`, with the compiler under the given stack size, and the exit code
# is compared with the expected value. One line per probe:
#   name n=COUNT result seconds
# result is ok, wrong(got X want Y), rejected(first error), crash(signal or exit code) or timeout. The
# `over-*` probes are one past a limit: they pass when the compiler accepts them or rejects them with a
# diagnostic, and fail when it crashes. The exit status is 0 only when every probe passed.
#
# The sizes are the guaranteed minimums: 63 levels of expression nesting, 127 levels of statement nesting,
# chains of 1024 operands, links or arms, 16 distinct atoms in the requirements compared at once, and 16 integer
# arms in one alias chain that names target facts.
set -u
if [ $# -lt 2 ]; then sed -n '2,31p' "$0" | sed 's/^# \{0,1\}//'; exit 2; fi
CAMPC=$1; STACK=$2; shift 2
repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)" || exit 2
PY=python3; command -v python3 > /dev/null 2>&1 || PY=python
exec "$PY" -I - "$repo_root" "$CAMPC" "$STACK" "$@" <<'PYEOF'
import os, shutil, subprocess, sys, tempfile, time

repo, campc, stack = sys.argv[1:4]
if os.path.exists(campc): campc = os.path.abspath(campc)
group, only, timeout, keep, stress_n, listing, emit = 'limits', '', 300, '', 20000, False, ''
overrides = {}
args = sys.argv[4:]
i = 0
while i < len(args):
    a = args[i]
    if a == '--group': group = args[i + 1]; i += 2
    elif a == '--only': only = args[i + 1]; i += 2
    elif a == '--timeout': timeout = int(args[i + 1]); i += 2
    elif a == '--keep': keep = args[i + 1]; i += 2
    elif a == '--stress-n': stress_n = int(args[i + 1]); i += 2
    elif a == '--n':
        k, v = args[i + 1].split('='); overrides[k] = int(v); i += 2
    elif a == '--list': listing = True; i += 1
    elif a == '--emit': emit = args[i + 1]; i += 2
    else: sys.exit('unknown option ' + a)

EXPR, STMT, CHAIN, ATOMS, ARMS = 63, 127, 1024, 16, 16

PRELUDE = '''int id(int v) => v;
int inc(int v) => v + 1;
int apply(fn int(int) f, int v) => f(v);
fixed int[4] A = { 1, 2, 3, 3 };
fixed int[4] K = { 0, 1, 2, 3 };
'''
# Two static arrays: `A` climbs 0 -> 1 -> 2 -> 3 and stays; `K` is the identity on 0..3. They are static so that a
# lambda that reads them captures nothing.
LOCALS = ''

def main_source(prelude, body):
    return prelude + 'export int main()\n{\n' + body + '}\n'

def ret(expr):
    # The expression is the whole initializer of `v`, so that the probe's own wrapper adds no nesting level. The
    # result is masked to 0..63 and shifted into 20..83 so that a failed compile (exit code 1) never matches.
    return '\tint result = ' + expr + ';\n\treturn (result & 63) + 20;\n'

def want(value):
    return (value & 63) + 20

# ----- expression nesting: every wrapper puts its operand one level deeper
def lambda_wrap(text, n):
    # apply(p1 => apply(p2 => ... text ..., 0), 0): a call argument and a lambda body are two levels
    if n % 2: text = '(' + text + ')'
    for layer in range(n // 2, 0, -1):
        text = 'apply(p%d => %s, 0)' % (layer, text)
    return text

def mixed_wrap(text, n):
    # Wrappers that keep the value of the operand: (), id(), K[], (int), apply(q => , 0) and ~~
    # An index operand that holds a call needs a cast to convert to the index type (the bootstrap rejects int to nuint
    # otherwise), so the index wrapper writes the cast itself and costs two levels
    order = ['(', 'K[(int)', 'id(', '(int)', '(', 'K[(int)', 'apply', '~~']
    used, step, lam = 0, 0, 0
    while used < n:
        w = order[step % len(order)]; step += 1
        cost = 2 if w in ('apply', '~~', 'K[(int)') else 1
        if used + cost > n: w, cost = '(', 1
        if w == '(': text = '(' + text + ')'
        elif w == 'id(': text = 'id(' + text + ')'
        elif w == 'K[(int)': text = 'K[(int)' + text + ']'
        elif w == '(int)': text = '(int)' + text
        elif w == '~~': text = '~~' + text
        else:
            lam += 1
            text = 'apply(q%d => %s, 0)' % (lam, text)
        used += cost
    return text

def expression(kind, n):
    """Returns (expression text, value) for n nested levels of one kind."""
    if kind == 'paren':  return '(' * n + '1' + ')' * n, 1
    if kind == 'call':   return 'inc(' * n + '1' + ')' * n, 1 + n
    if kind == 'cast':   return '(int)' * n + '1', 1
    if kind == 'prefix': return '~' * n + '0', (-1 if n % 2 else 0)
    if kind == 'lambda': return lambda_wrap('1', n), 1
    if kind == 'mixed':  return mixed_wrap('1', n), 1
    if kind == 'index':
        v = 0
        for _ in range(n): v = [1, 2, 3, 3][v]
        return 'A[' * n + '0' + ']' * n, v
    raise ValueError(kind)

def operand_probe(kind, n, extra=0):
    """Assignment right operands and conditional true operands, which are expression levels of their own.
    assign: `a0 = (a1 = (... = 9))`, n assignments and n - 1 parentheses, 2n - 1 levels
    compound: `a0 += a1 += ... += a(n-1)`, n operands, n - 1 levels
    true: `t ? t ? ... 1 : 0 : 0`, n conditionals, n levels
    truemix: `(t ? (t ? ... (1) : 0) : 0)`, n conditionals and n + 1 parentheses, 2n + 1 levels
    extra wraps the whole expression in that many more parentheses (one level each)."""
    names = ''.join('\tint a%d = 1;\n' % k for k in range(n)) if kind in ('assign', 'compound') else '\tbool t = true;\n'
    if kind == 'assign':
        text = 'a%d = 9' % (n - 1)
        for k in range(n - 2, -1, -1): text = 'a%d = (%s)' % (k, text)
        value = 9
    elif kind == 'compound':
        text = ' += '.join('a%d' % k for k in range(n))
        value = n
    elif kind == 'true':
        text, value = 't ? ' * n + '1' + ' : 0' * n, 1
    else:
        text, value = '(t ? ' * n + '(1)' + ' : 0)' * n, 1
    text = '(' * extra + text + ')' * extra
    if kind == 'compound':
        body = names + '\tint w = ' + text + ';\n' + ret('w + a1')
        return main_source('', body), want(n + n - 1)
    return main_source('', names + '\tint w = ' + text + ';\n' + ret('w')), want(value)

def expr_probe(kind, n):
    if kind == 'init':
        # nested brace initializers need a nest of struct types: T1 { int v }, T2 { T1 a }, ...
        types = 'struct T1\n{\n\tint v;\n}\n'
        for level in range(2, n + 1):
            types += 'struct T%d\n{\n\tT%d a;\n}\n' % (level, level - 1)
        path = 'a.' * (n - 1) + 'v'
        body = '\tT%d t = %s5%s;\n' % (n, '{ ' * n, ' }' * n) + ret('t.' + path)
        return main_source(types, body), want(5)
    if kind == 'method':
        # a receiver call whose argument is the next receiver call: `s.add(s.add(...))`
        types = 'struct Adder\n{\n\tint offset;\n\tint add(int v) => this.offset + v;\n}\n'
        body = '\tAdder s = { 1 };\n' + ret('s.add(' * n + '0' + ')' * n)
        return main_source(types, body), want(n)
    if kind == 'indirect':
        # a call through a function value whose argument is the next such call: `f(f(...))`
        body = '\tfn int(int) f = inc;\n' + ret('f(' * n + '1' + ')' * n)
        return main_source(PRELUDE, body), want(1 + n)
    text, value = expression(kind, n)
    return main_source(PRELUDE, LOCALS + ret(text)), want(value)

# ----- statement nesting
def statements(n, innermost):
    out, closers = '', []
    order = ['{', 'if', 'ifbare', 'for', 'while']
    for level in range(n):
        w = order[level % len(order)]
        if w == '{':      out += '{\n'; closers.append('}\n')
        elif w == 'if':   out += 'if (r >= 0) {\n'; closers.append('}\n')
        elif w == 'ifbare': out += 'if (r >= 0)\n'
        elif w == 'for':  out += 'for (int i%d = 0; i%d < 1; i%d++) {\n' % (level, level, level); closers.append('}\n')
        else:             out += 'while (r >= 0) {\n'; closers.append('break;\n}\n')
    out += innermost
    for c in reversed(closers): out += c
    return out

def stmt_probe(n):
    body = LOCALS + '\tint r = 0;\n' + statements(n, '\tr = 5;\n') + ret('r')
    return main_source(PRELUDE, body), want(5)

def combined_probe(blocks):
    text, value = expression('mixed', EXPR)
    # the expression is the initializer of a local, because the right operand of `r = ...` would be one more level
    body = LOCALS + '\tint r = 0;\n' + '{\n' * blocks + '\tint q = %s;\n\tr = q;\n' % text + '}\n' * blocks + ret('r')
    return main_source(PRELUDE, body), want(value)

# ----- chains
LINK = 'struct Link\n{\n\tLink* next;\n\tint value;\n}\n'
NODE = 'struct Node\n{\n\tNode* self;\n\tint value;\n\tNode* get() => this.self;\n}\n'

def chain_probe(kind, n):
    if kind == 'plus':
        return main_source('', '\tint x = 1;\n' + ret('x' + ' + x' * (n - 1))), want(n)
    if kind in ('and', 'or'):
        op, base, last = (' && ', 'true', 'true') if kind == 'and' else (' || ', 'false', 'true')
        body = '\tbool t = true;\n\tbool f = false;\n'
        operands = ['t'] * n if kind == 'and' else ['f'] * (n - 1) + ['t']
        body += '\tbool b = ' + op.join(operands) + ';\n\treturn b ? 77 : 3;\n'
        return main_source('', body), 77
    if kind == 'member':
        body = '\tLink node = default;\n\tnode.next = &node;\n\tnode.value = 7;\n\tLink* start = &node;\n'
        body += '\tint deep = start' + '.next' * (n - 1) + '.value;\n' + ret('deep')
        return main_source(LINK, body), want(7)
    if kind == 'postfix':
        # A call counts as a link of its own (`.get()` is two: the member and the call), so the chain is built
        # from links until it holds exactly n of them, the last being `.value`.
        units, text, count, j = [('.self', 1), ('[0]', 1), ('.get()', 2)], '', 0, 0
        while count < n - 1:
            unit, size = units[j % 3]; j += 1
            if count + size > n - 1: unit, size = '.self', 1
            text += unit; count += size
        chain = text + '.value'
        body = '\tNode node = default;\n\tnode.self = &node;\n\tnode.value = 7;\n\tNode* p = &node;\n'
        body += '\tint deep = p' + chain + ';\n' + ret('deep')
        return main_source(NODE, body), want(7)
    if kind == 'elseif':
        body = '\tint v = %d;\n\tint r = 0;\n' % (n - 1)
        for j in range(n):
            body += ('\t' if j == 0 else '\telse ') + 'if (v == %d) r = %d;\n' % (j, j)
        return main_source('', body + ret('r')), want(n - 1)
    if kind == 'ternary':
        text = str(n - 1)
        for j in range(n - 2, -1, -1):
            text = 'v == %d ? %d : %s' % (j, j, text)
        return main_source('', '\tint v = %d;\n' % (n - 1) + ret(text)), want(n - 1)
    raise ValueError(kind)

def requirement_probe(n):
    # A declaration whose requirement names n atoms is used by a caller under the same requirement: the compiler
    # proves the use by enumerating the atoms of both. 16 distinct atoms are guaranteed to be decided.
    atoms = ['A%d' % j for j in range(1, n + 1)]
    guard = ' && '.join(atoms)
    source = 'requires (' + guard + ') int need() { return 1; }\n'
    source += 'requires (' + guard + ') int caller() { return need(); }\n'
    source += 'export int main() { return 7; }\n'
    return source, 7, ''.join('-d %s=false\n' % a for a in atoms)

def vocabulary_probe(n):
    # n different flags, each guarding one declaration and one use: no single proof compares more than one atom, so
    # the number of flags a build names is not limited to the 16 of one proof.
    atoms = ['B%d' % j for j in range(1, n + 1)]
    source = ''
    for a in atoms:
        source += 'requires (%s) int need_%s() { return 1; }\n' % (a, a)
        source += 'requires (%s) int use_%s() { return need_%s(); }\n' % (a, a, a)
    source += 'export int main() { return 7; }\n'
    return source, 7, ''.join('-d %s=false\n' % a for a in atoms)

def requirement_text_probe(n):
    # A field under a `requires` condition of n characters: the compiler keeps the condition's text (at most 256
    # characters with its parentheses) for the field's layout. 254 characters are guaranteed to be accepted; one
    # more is a diagnostic.
    condition = 'A1' + ' ' * (n - 2)
    source = 'struct Holder { requires (' + condition + ') int field; }\n'
    source += 'export int main() { return 7; }\n'
    return source, 7, '-d A1=false\n'

def capture_text_probe(n):
    # A call omits a `sourceof(c)` default, so the compiler captures the text of the argument, here a name of n
    # characters (a quote or backslash would count twice). 252 characters are guaranteed to be accepted; one more is
    # a diagnostic (SEMANTIC_SOURCE_CAPTURE_LIMIT).
    name = 'b' * n
    source = 'int use(bool c, string message = sourceof(c)) { return 7; }\n'
    source += 'export int main() { bool ' + name + ' = true; return use(' + name + '); }\n'
    return source, 7

def alias_arms_probe(n):
    # One alias chain whose conditions name target facts has n integer arms: n - 1 guarded arms, each alias naming
    # the next as its fallback, and the last fallback. The running target chooses the arm, so the program returns
    # the same value for every arm. 16 arms are guaranteed to be accepted; one more is a diagnostic.
    facts = ['SYSABI_DARWIN', 'SYSABI_GLIBC', 'ARCH_X86', 'OS_WINDOWS', 'OS_LINUX', 'OS_MACOSX']
    types = ['int', 'long']
    source = ''
    for j in range(1, n):
        fallback = 'wide%d' % (j + 1) if j < n - 1 else types[(j + 1) % 2]
        source += 'alias wide%d = configured(%s): %s, %s;\n' % (j, facts[(j - 1) % len(facts)], types[j % 2], fallback)
    source += 'export int main() { wide1 v = 7; return (int)v; }\n'
    return source, 7

def probes():
    out = []
    def add(name, size, make): out.append((name, overrides.get(name, size), make))
    if group in ('limits', 'all'):
        for kind in ('paren', 'call', 'index', 'cast', 'lambda', 'prefix', 'init', 'mixed', 'method', 'indirect'):
            add('expr-' + kind, EXPR, lambda n, kind=kind: expr_probe(kind, n))
        add('expr-assign', 32, lambda n: operand_probe('assign', n))
        add('expr-compound', 64, lambda n: operand_probe('compound', n))
        add('expr-true', EXPR, lambda n: operand_probe('true', n))
        add('expr-truemix', 31, lambda n: operand_probe('truemix', n))
        add('stmt-mixed', STMT, stmt_probe)
        add('combined-63', 63, combined_probe)
        add('combined-127', STMT, combined_probe)
        for kind in ('plus', 'and', 'or', 'member', 'postfix', 'elseif', 'ternary'):
            add('chain-' + kind, CHAIN, lambda n, kind=kind: chain_probe(kind, n))
        add('over-expr', EXPR + 1, lambda n: expr_probe('paren', n))
        add('over-assign', 32, lambda n: operand_probe('assign', n, 1))
        add('over-compound', 65, lambda n: operand_probe('compound', n))
        add('over-true', EXPR + 1, lambda n: operand_probe('true', n))
        add('over-truemix', 31, lambda n: operand_probe('truemix', n, 1))
        add('over-stmt', STMT + 1, stmt_probe)
        add('req-atoms', ATOMS, requirement_probe)
        add('over-req-atoms', ATOMS + 1, requirement_probe)
        add('req-vocabulary', 64, vocabulary_probe)
        add('req-text', 254, requirement_text_probe)
        add('over-req-text', 255, requirement_text_probe)
        add('capture-text', 252, capture_text_probe)
        add('over-capture-text', 253, capture_text_probe)
        add('alias-arms', ARMS, alias_arms_probe)
        add('over-alias-arms', ARMS + 1, alias_arms_probe)
    if group in ('stress', 'all'):
        for kind in ('plus', 'and', 'member', 'postfix', 'elseif', 'ternary'):
            add('stress-' + kind, stress_n, lambda n, kind=kind: chain_probe(kind, n))
    return [p for p in out if only in p[0]]

def write_probe(name, n, make, root):
    made = make(n)
    source, expected = made[0], made[1]
    extra = made[2] if len(made) > 2 else ''
    directory = os.path.join(root, name)
    os.makedirs(directory, exist_ok=True)
    with open(os.path.join(directory, 'main.camp'), 'w', newline='\n') as f: f.write(source)
    with open(os.path.join(directory, 'probe.campbuild'), 'w', newline='\n') as f:
        f.write('--nostdlib\n--artifact exec\n--name probe\n' + extra + 'main.camp\n')
    return directory, expected

def run_probe(name, n, make, root):
    directory, expected = write_probe(name, n, make, root)
    command = [campc, 'run', 'probe.campbuild']
    if stack != 'native':
        command = ['bash', '-c', 'ulimit -s "$1" && shift && exec "$@"', 'bash', stack] + command
    start = time.time()
    try:
        done = subprocess.run(command, cwd=directory, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, timeout=timeout, text=True, errors='replace')
    except subprocess.TimeoutExpired:
        return 'timeout', False, time.time() - start
    elapsed = time.time() - start
    rc, text = done.returncode, done.stdout
    over = name.startswith('over-')
    errors = [l.strip() for l in text.splitlines() if 'error' in l.lower()]
    first_error = next((l for l in errors if 'invalid source' not in l), errors[0] if errors else '')
    if rc < 0 or rc > 127: return 'crash(%s)' % (('signal %d' % -rc) if rc < 0 else ('exit %d' % rc)), False, elapsed
    if rc == expected: return 'ok', True, elapsed
    if first_error and rc == 1:
        # one past the limit: a diagnostic is a pass; within the limits, a rejection is a failure
        return 'rejected(%s)' % first_error[:110], over, elapsed
    return 'wrong(got %d want %d)' % (rc, expected), False, elapsed

selected = probes()
if listing:
    for name, n, _ in selected: print('%s n=%d' % (name, n))
    sys.exit(0)
if emit:
    for name, n, make in selected: write_probe(name, n, make, emit)
    print('probe-limits: wrote %d probes to %s' % (len(selected), emit))
    sys.exit(0)
if keep:
    root = keep
else:
    scratch = os.path.join(repo, 'tmp', 'probe-limits')
    os.makedirs(scratch, exist_ok=True)
    root = tempfile.mkdtemp(prefix='run.', dir=scratch)
os.makedirs(root, exist_ok=True)
failed = 0
for name, n, make in selected:
    result, passed, seconds = run_probe(name, n, make, root)
    if not passed: failed += 1
    print('%-14s n=%-6d %-8s %6.1fs  %s' % (name, n, 'PASS' if passed else 'FAIL', seconds, result), flush=True)
print('probe-limits: %d probes, %d failed (stack=%s, %s)' % (len(selected), failed, stack, campc), flush=True)
if not keep: shutil.rmtree(root, ignore_errors=True)
sys.exit(1 if failed else 0)
PYEOF
