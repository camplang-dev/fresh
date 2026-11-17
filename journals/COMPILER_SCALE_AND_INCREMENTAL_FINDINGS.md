# Compiler scale, stack use and incremental parsing: findings and recommendations

Written 2026-11-10 during the B7.23 closeout (Stage 7), by the closeout agent, at the owner's request. This
work is out of scope for B7 and is recorded so a later agent can pick it up without redoing the
investigation. Nothing described under "Recommendations" has been implemented.

Removal trigger: delete this file when the recommended work packages are done (or consciously dropped)
and a scaling gate exists in `tools/` or in the test suites. Appendix A holds a probe harness that is
scratch tooling; move it into `tools/` when a gate is built, and delete the copy here.

## 1. Summary

1. **Incremental parsing is not implemented.** `reparse()` (`camp-syntax/src/camp_parser.camp`) parses the
   whole file again and then matches node IDs against the previous tree (`assignReparseSyntaxIds`). IDs of
   unchanged subtrees are stable across edits, but every edit costs a full lex and parse. The architecture
   plan describes something different (re-lex a conservative window, reuse enclosing boundaries, share
   unaffected green subtrees; criterion SYN.3).
2. **Recursive descent does not by itself prevent incrementality.** Incremental recursive descent parsers
   exist (Roslyn, TypeScript). What makes incremental parsing work is an immutable tree with reusable nodes
   at boundaries and a re-lexed window, neither of which depends on the parsing technique. The parser here
   is recursive descent for nested constructs (parentheses, blocks, calls, lambdas), guarded by a depth
   counter (`PARSER_MAX_DEPTH = 64`).
3. **The stack problems come from list-shaped constructs that are processed by recursion.** Recursion should
   follow nesting; sequences and chains should be loops. Several are not: operator chains (in lowering),
   postfix chains, `else if` chains, ternary chains and assignment chains. Each either overflows the stack
   or is rejected as "nests too deeply" at sizes a program can legitimately reach.
4. **Some paths are quadratic**, notably the way lowering and constant folding find the operands of a value
   (a scan over every operand of the body, per value). This matters for an LSP, where any edit inside a
   large body pays the cost.
5. **Windows (1 MB main thread stack) fails earlier than macOS and Linux (8 MB).** Release `campc` crashes
   on chains of about 240 operands and `else if` chains of about 225 arms. The Debug test harness crashes on
   12 nested parenthesized operands.
6. The caps that exist today (`PARSER_MAX_CHAIN = 256`, `PARSER_MAX_POSTFIX_CHAIN = 100`, tree depth 320,
   nesting 64) were added in B7.23 Stage 2 to turn crashes into diagnostics. They hide the recursion
   problems rather than fix them, and 256 is above what Windows Release survives.

## 2. Method and confidence

Everything below was measured or read directly unless it says otherwise.

- **Measured.** beta Release `campc` on macOS (clang, x64), with the stack limited to 1 MB by
  `ulimit -s 1024` to approximate the Windows main thread, and with `PARSER_MAX_CHAIN` and
  `PARSER_MAX_POSTFIX_CHAIN` temporarily raised to 1000000 where the text says "caps lifted". The source was
  restored and the Release build redone afterwards; the tree contains no trace of these experiments.
  Windows and WSL Ubuntu figures come from the Stage 7 cross-platform sweep (bootstrap `df7a1df7` on all
  three hosts).
- **Read, not measured.** The `reparse` implementation, the architecture plan text, the parser and lowering
  source named below.
- **Approximate.** A name-based static call graph (section 7) over-connects, so group sizes are indicative
  only.
- **Not examined.** The workspace and semantic incremental store behaviour per edit; generics, overload
  sets, deeply nested generic arguments, interface lists, expansion and the interpreter as scale axes; any
  profile of where the quadratic time goes beyond the operand scan. Do not read the absence of a finding
  there as a clean result.

## 3. Incremental parsing status

- `reparse(previous, source, edit)` validates the edit, calls `parse(source)` (full lex and parse), then
  `assignReparseSyntaxIds` walks the old and new trees together assigning the old IDs to nodes that
  `parserReusableNode` accepts. Result: stable IDs, O(file) work.
- The architecture plan (`journals/plans/3-camp-compiler-architecture-plan.md`, syntax section around the
  text "Incremental parsing re-lexes a conservative window", and criterion **SYN.3** "Random edit sequences
  make incremental and clean full parse equivalent") describes the intended design: green nodes are
  immutable, position-independent records in per-tree arenas; red nodes are lazy cursors; an edit re-lexes a
  window, finds reusable enclosing boundaries and shares unaffected green subtrees; a full parse fallback
  must produce an equivalent tree and diagnostics. Section 9 of the plan covers the semantic query graph
  (per-body queries, fingerprints, invalidation table).
- The existing tests (`camp-syntax/tests/camp_parser_incremental_tests.camp`) check ID reuse for two edits.
  There is no random-edit equivalence test.
- The workspace README documents a bounded incremental store that keeps one generation of compact query
  results. Whether an edit inside one function body re-binds only that body, and what it costs, was not
  measured here.

## 4. Recursion along the wrong axis

### 4.1 Where the parser recurses

`parserEnterRecursion` (`camp_parser_core.camp`) counts nesting and fails at `PARSER_MAX_DEPTH = 64`
(blocks, parentheses and operator prefixes count 1, a call 2, a lambda 3, per the diagnostic text). That is
nesting-shaped and acceptable. List-shaped parts:

- **Binary operator chains** are a loop in `parseSyntaxBinaryExpression` producing one flat
  `BINARY_EXPRESSION` with `BINARY_EXPRESSION_PART` children. `PARSER_MAX_CHAIN = 256` is a cap on that
  loop, added so that later stages would not crash (it is not a parser need).
- **Postfix chains** (member access, call, index) are also a loop, capped by `PARSER_MAX_POSTFIX_CHAIN = 100`.
- **Ternary chains** (`c1 ? a : c2 ? b : ...`) recurse: `parseSyntaxConditionalExpression` calls
  `parseSyntaxExpression` for the arms. With the 64 limit, a chain of about 65 arms is rejected with
  "Source nests too deeply" (60 arms compiled, 70 were rejected). A lookup-table style ternary is a valid
  program.
- **Assignment chains** (`x = x = ... = 1`) recurse the same way (300 links rejected; the threshold was not
  measured).
- **`else if`** is an `if` statement inside the `else` of the previous one, so every stage that walks
  statements sees a nesting axis. The parser did not reject long chains (why was not examined), but the
  compiler overflowed at 1000 arms on a 1 MB stack. Which stage recurses (binder, lifetime analysis,
  lowering) was not identified; find it with the lldb recipe in section 4.4 before fixing.
- `PARSER_MAX_TREE_DEPTH = 320` (`firstNodeBeyondDepth`) backs the caps up by rejecting trees whose node
  depth exceeds 320. How it interacts with deep but legitimate trees was not examined.

### 4.2 Where lowering recurses (the operator chain crash)

The semantic expression for `a + b + c + ...` is a left-deep tree whose depth equals the operand count.
Lowering walks it by recursion: the crash backtrace of an 800-operand chain at a 1 MB stack on macOS
showed 340 repetitions of

```
scalarLowerValue -> scalarLowerValueCore -> scalarLowerValueBinary
                 -> scalarEmitValueOperands -> scalarLowerValue
```

(`camp-lowering/src/camp_scalar_values.camp`), about 3 KB of stack per operand on macOS Release and about
4.5 KB on Windows Release. The data per operand is about 100 bytes; the cost is frame size of large
functions. Constant folding (`scalarFoldConstant`, `camp_scalar_fold.camp`) recurses too, but stops at
depth 32 (`depth > 32` returns false), so it is not the overflow; it is, however, called from every value
(see 5).

### 4.3 Measured thresholds (caps lifted, macOS Release, 1 MB stack)

| Shape | Result |
|---|---|
| `+` chain, literals or variables | 300 compiles; 1000 crashes (segfault) |
| `&&` and `\|\|` chains | 300 compiles; 1000 crashes |
| postfix chain `p.me().me()...` and `p.n.n...` | 300 crashes |
| `else if` chain | 1000 crashes (no cap exists for it) |
| ternary chain | 60 compiles; 70 rejected "nests too deeply" |
| assignment chain | 300 rejected "nests too deeply" |
| `if` nested 300 deep | rejected "nests too deeply" (a nesting axis, expected) |
| 1000 functions each calling the previous | compiles (Stage 2 explicit dependency stack) |

At 8 MB on macOS with the caps lifted, an 800-operand chain compiles in 1.4 s and 2000 operands in 5 s; a
20000-operand chain ran for 430 s and then segfaulted.

### 4.4 How the crash was located

`ulimit -s 1024`, then `lldb -b -o run -k "thread backtrace -c 3000" -k quit -- campc run probe.campbuild`,
then tally the `frame #` lines by function name. A plain `bt` after the stop printed nothing in batch mode;
the `-k` on-crash form works.

### 4.5 Windows figures (Stage 7 sweep)

- Release `campc` on Windows: a `+` or `&&` chain compiles at 224 operands and crashes at 240 (the cap is
  256); `else if` compiles at 200 arms and crashes at 225. macOS and WSL compile all of these. Nesting
  `v + (v + (...))` is fine up to the 64-level limit in Release.
- Debug (the lane `campc test` builds): 12 nested parenthesized operands crash the harness; 9 pass. This
  fails the `camp-wir` suite (`wirRegisterSpill`) and the camp-testsuite groups 01 and 21 on Windows. They
  passed on 2026-11-05. The cause was found by experiment: Stage 2 raised
  `SEMANTIC_SIGNATURE_TEXT_CAPACITY` and `SEMANTIC_EXECUTABLE_TEXT_CAPACITY` from 96 to 256
  (`camp_signature_types.camp`, `camp_executable_types.camp`, commit 7663a4f0). There are about 100
  `fixed char[...]` name buffers in recursive binder frames (45 in `camp_body_bind.camp`, 35 in
  `camp_executable_bind.camp`, 14 in `camp_expression_bind.camp`, and others); with both back at 96, 12
  levels pass. Per nesting level a Debug frame set costs on the order of 90 to 110 KB, so the 64-level limit
  is out of reach for the Debug build on a 1 MB stack even at 96. In Release the three suites pass except
  group 01 (golden 01-1-31, the operator chain).
- Linux and macOS Debug and Release pass everything.

## 5. Quadratic and superlinear paths

Single full compile of `campc run`, wall time, macOS Release (the same shape at three sizes; see Appendix A
for the generator):

| Shape (n items) | n=1000 | n=2000 | n=4000 |
|---|---|---|---|
| distinct string literals | 0.3 s | 1.3 s | 4.0 s |
| lambdas passed to a call | 0.7 s | 2.0 s | 6.9 s |
| sequential `try/finally` | 0.4 s | 1.0 s | 3.1 s |
| struct fields | 0.2 s | 0.4 s | 1.5 s |
| `if` sequence | 0.4 s | 0.7 s | 1.7 s |
| `while` sequence | 0.3 s | 0.5 s | 1.5 s |
| `+` chain (caps lifted, 8 MB) | n=800: 1.4 s | n=2000: 5 s | n=20000: 430 s |

Roughly linear up to 4000: plain statements, locals (also each reading the previous), functions, globals,
structs, enum members, `switch` cases, array literal items, string literal length, methods, sequential
blocks, long comments.

Identified cause for the chain case (read, not profiled): lowering and constant folding find the operands of a
semantic value by scanning every operand of the body and keeping those whose owner is the value, for each
value. Sites:

- `camp-lowering/src/camp_scalar_fold.camp` (in `scalarFoldConstant`, the `for operandIndex` loop)
- `camp-lowering/src/camp_scalar_values.camp` (lines near 115, 408, 772, 810, 1100, 1567)
- `camp-lowering/src/camp_scalar_statements.camp` (near 1402) and `camp_scalar_callables.camp` (near 767)

`scalarFoldConstant` is also called at every value from `scalarLowerValueCore` with depth 0 and itself walks
up to 32 levels, so a chain pays that per operand as well.

The causes of the string-literal, lambda, `try/finally` and struct-field growth were not profiled. Stage 2
already recorded one more: a 2000-arm `else if` chain took 65 s (500 arms 1.2 s), tracked as ticket d69f.

## 6. Other findings that are not stack overflows

- 300-deep inheritance chains and 300-deep nested structs are rejected with "Unsupported type for the
  current lowering target"; 100 deep works. This is a valid program given a misleading diagnostic (or a
  hidden cap). Not investigated.
- More than about 400 cleanup regions in a body (1000 `new ... finally delete` locals) report "A compiler
  resource limit was reached" (a Stage 2 cap, 400 regions; named in the Stage 2 record).
- The other Stage 2 ceilings (16 parameters per signature, 32 call arguments, 128 lambda captures) are
  owner-ruled and outside this document. Nesting 64 is part of the recursion model (work package 6).

## 7. Static recursion map (approximate)

A scratch script (Appendix B) builds a name-based call graph and reports strongly connected groups.
Counts are over-connected by name collisions. Indicative result: `camp-syntax` 11 recursive groups (type and
parameter parsing, conditional formulas, statements); `camp-semantics` 83 (expression binding, executable
lowering, lifetime, constant evaluation, type binding, async lowering); `camp-lowering` one group of about
216 functions (value, statement and call lowering are mutually recursive); `camp-expansion`, `camp-wir`,
`wstn-emit`, `wstn-read`, `wstn-verify` and `wstn-materialize` have almost none. The interpreter has an
explicit call depth of 1024 and does not recurse on the host stack for program calls. This is a tree-walking
compiler, which is normal; the risk is any list-shaped axis encoded as nesting, and the axes probed in
sections 4 and 5 are the ones found so far, not a complete list.

## 8. Recommendations

Work packages in dependency order. Each should be its own stage or ticket set with the owner's approval
(new tickets and new goldens need it).

1. **Iterative chains in lowering.** Lower binary and comparison chains by walking down the left spine with
   an explicit stack (or by iterating the flat parts the semantic layer already has), emitting bottom-up in
   the same order as today so the lowered fragments are unchanged. Cover `scalarLowerValueBinary` and
   `scalarEmitValueOperands`; then postfix chains (member, call, index) and the constant folder. Acceptance:
   a 20000-operand chain and a 5000-link postfix chain compile at a 1 MB stack on all three hosts.
2. **Indexed operand access.** Give every semantic executable value a contiguous operand range (first
   operand index plus count) or a per-owner index built once per body, and replace the ten scan sites in
   section 5. Make the constant folder memoize or fold bottom-up once per value instead of per call.
   Acceptance: chain compile time is linear within noise from 1000 to 20000 operands.
3. **`else if`, ternary and assignment chains.** Make the parser build these without host recursion (an
   explicit stack that yields the same right-nested tree, so CST goldens and metadata do not change), and
   make binder, lifetime analysis and lowering walk the else-if spine iteratively. Acceptance: a 5000-arm
   `else if` and a 1000-arm ternary compile at 1 MB; remove the ticket d69f time as part of this.
4. **Remove `PARSER_MAX_CHAIN` and `PARSER_MAX_POSTFIX_CHAIN`** once 1 and 3 hold, keep a limit only where a
   real resource (node count, memory budget) bounds it, and report it by name. The goldens that pin today's
   caps (01-1-31, 01-1-32, 01-2-10, 01-2-11, 01-2-12; the checklist rows say they are beta ceilings the
   bootstrap does not have) must change with it, which needs the owner's approval.
5. **Frame size.** Take the roughly 100 `fixed char[SEMANTIC_*_TEXT_CAPACITY]` name buffers out of recursive
   binder frames (build the name in a per-analysis scratch buffer, or heap-allocate only for long names),
   keeping 255-character identifiers legal. Then re-measure the Windows Debug nesting depth. The goal is the
   64-level nesting limit working on a 1 MB Debug stack. If frames cannot shrink enough, the alternatives are
   a larger stack for the compile (a worker thread with an explicit stack size; the standard library has no
   thread API, only timer externs) or a bootstrap link option, which is a bootstrap decision.
6. **Decide what the nesting limit is for.** `PARSER_MAX_DEPTH = 64` protects the recursive parser and the
   recursive binder and lowering walkers. Either keep it as a documented, tested ceiling that every host
   survives in Debug and Release, or make the walkers iterative or stack-aware. Add a uniform stack or depth
   guard to the recursive walkers (as Roslyn does with a sufficient-stack check) so exceeding a limit is a
   named diagnostic and never a crash.
7. **A real incremental parse** (largest item, independent of 1 to 6). Re-lex a window around the edit,
   reparse the smallest enclosing reusable boundary (member, declaration, statement list), splice reused
   green subtrees, and fall back to the full parse on doubt. Keep `assignReparseSyntaxIds` semantics for
   stable IDs. Add the SYN.3 random-edit equivalence test (incremental tree and diagnostics equal a clean
   parse) and a cost measurement: edit cost for a one-character change in a 50000-line file must not grow
   with file size beyond the reparsed region. Then measure the semantic layer per edit (re-bind of only the
   edited body, section 9 of the plan) and record the numbers.
8. **A scaling gate.** Promote Appendix A into `tools/` (and a PowerShell twin, or a Camp `@test` if the
   test runner can set a stack limit) running the shape probes at a 1 MB stack with a time-doubling check,
   on all three hosts, as part of the cross-platform sweep. Without it these regressions return silently;
   the Stage 2 caps were calibrated on macOS only and were wrong for Windows.
9. **Investigate the 300-deep hierarchy and struct nesting rejection** (section 6) and the superlinear
   shapes in section 5 with a profiler (string literals, lambdas, `try/finally`, struct fields).

## 9. Current state of the tree

- Language minimums (steering 24, tix 3ea6): 63 levels of expression nesting, 127 levels of statement
  nesting, chains of 1024 operands, links or arms. The parser counts them in `camp-syntax/src/camp_parser_model.camp`:
  `PARSER_MAX_EXPRESSION_DEPTH = 63`, `PARSER_MAX_STATEMENT_DEPTH = 127`, `PARSER_MAX_DECLARATION_DEPTH = 64`,
  `PARSER_MAX_TYPE_DEPTH = 64`, `PARSER_MAX_STACK_DEPTH = 1024`. The right operand of an assignment (simple or
  compound) and the true operand of a conditional are expression levels of their own (owner decision 2026-11-17,
  steering 26; the separate `PARSER_MAX_OPERAND_DEPTH` is gone); a conditional's false operand stays a chain link.
  Chain limits no longer exist (`PARSER_MAX_CHAIN`, `PARSER_MAX_POSTFIX_CHAIN` and `PARSER_MAX_TREE_DEPTH` are gone).
- Work packages 1, 3, 4 and 8 are done: binary, postfix, `else if` and conditional chains are walked without
  recursion in parser, binder, lowering and the name table; the frames of the nesting path were cut (cold code
  out of the recursive functions, helpers taking pointers, state structs for cross-phase locals) until every
  limit fits Debug `campc` under `ulimit -s 768` on macOS; `tools/probe-limits.sh` is the scaling gate.
  Packages 2, 5 and 6 are partly met: nesting works at the language minimums, but section 5's quadratic scans
  remain (1024-link postfix compiles in 40 s Debug, 10 s Release on macOS; owner ruling: no stress probes beyond
  the guaranteed sizes).
- Parenthesized assignments were exponential in the parser: a lambda attempt parses the group as a parameter list,
  where `a1 = (...)` reads as a parameter with a default value, and then the group is parsed again, so `a0 = (a1 =
  (...))` took 2^depth work and hit the parser work limit at 7 levels (the bootstrap had the same symptom, its BUG-593).
  `tryParseSyntaxLambdaExpression` now scans the tokens to the matching `)` and tries the parameter list only when `=>`
  follows. Timed after the fix (Release, macOS): `expr-assign` at 11, 21 and 32 assignments and `expr-compound` at 21,
  43 and 64 operands all take about 50 ms, flat.
- A member call typed its arguments twice per level (once as a call on the primary, once as the member call),
  which made nested member calls exponential (`s.add(s.add(...))`, 14 levels took 5 s, 63 never finished). A
  member call now types them once.
- `SEMANTIC_SIGNATURE_TEXT_CAPACITY = 256`, `SEMANTIC_EXECUTABLE_TEXT_CAPACITY = 256`.
- Windows (MSVC, 1 MiB stack, Debug and Release) fits every limit as well: Debug frames are far larger than clang -O0
  (no slot sharing, a copy per call site), so the nesting paths needed their own splits (`scalarLowerValueCore`,
  `scalarLowerValueUnary`, `semanticExecutableAppendIndirectCall`, `semanticExecutableLowerKeyword`,
  `...LowerStatementBody`, `...LowerBlockFrom`). In Release, MSVC folds a helper that sits in the same C file into the
  caller, so a split inside one file does not shrink the frame: `expressionPostfixBindCallee` was 9168 bytes per call
  level because the alias lookup (a `SemanticNameScope`, which holds the whole import table) and the call resolution
  were folded into it. They now live in `camp_expression_call_resolve.camp`, a separate file and so a separate C
  translation unit, and the level cost dropped from about 16 KB to about 8 KB. Rule for recursive paths: a helper that
  holds a large local goes into another file; a split inside the same file only helps clang -O0 and MSVC Debug.
  Measuring a Release frame: relink the objects with `/MAP` (the exe comes out the same size) and resolve the
  `cdb` `k` offsets against the map; `tmp/BETA-019/s24/win/frames.py`.
- Large frames left off the probed nesting paths (clang -O0): `ExpressionPostfixBindMemberAccess` 9.7 KB,
  `validateSemanticCallArguments` 5.3 KB, `lifetimeCheckCall` 5.2 KB; Windows Debug still has
  `scalarLowerValueMember` (4.4 KB), `semanticExecutableLowerPostfixCall` (3.7 KB), `scalarLowerAggregate` (1.7 KB).
  Nested calls, member calls and indirect calls at 63 levels pass at 1 MiB on both hosts with the frames as they are.
- Related B7.23 commits: 7663a4f0 and b3b5f8e3 (Stage 2 caps and capacity), 479abb1b (project references of
  a build outside a `projects` tree), 38e11d62 (WIR string table order made host independent, found by the
  three-host byte comparison).

## Appendix A. Probe harness

Scratch copies live in `tmp/p229` (ignored). `gen.py KIND N OUT.camp` writes one program;
`run.sh KIND N` builds a project around it and runs beta Release `campc` with the stack limited to 1 MB,
printing exit code and wall time. Exit 139 is a segfault (stack overflow); exit 1 with "nests too deeply"
is the parser limit. Adjust `C=` to the Release executable of the host. A `PARSER_MAX_CHAIN` and
`PARSER_MAX_POSTFIX_CHAIN` edit is needed to see past the caps (restore it afterwards; rebuild with
`campc build camp-cli.campbuild -p RELEASE` from `camp-cli`).

`gen.py` kinds: `stmts locals localuse funcs globals structs fields enum switch elseif ifseq whileseq arrlit
strlit strlits interp methods overloads generics lambdas cleanups blocks namespaces params tryseq doc orchain
andchain terms varterms assignchain ternary fluent memberchain hierarchy structnest callchain ifnest`.
Some kinds (`interp`, `overloads`, `generics`, `namespaces`, `params`) were written quickly and produce
errors or unreferenced code; fix the generator before relying on them.

```python
import sys
kind=sys.argv[1]; n=int(sys.argv[2]); out=sys.argv[3]
H='extern void __intrinsic_log_i32(int value);\n'
R='\t__intrinsic_log_i32(r);\n\treturn 0;\n}\n'
M='export int main()\n{\n\tint r = 0;\n'
if kind=='stmts':
    s=H+M+''.join('\tr += 1;\n' for _ in range(n))+R
elif kind=='locals':
    s=H+M+''.join(f'\tint a{i} = {i};\n' for i in range(n))+'\tr = a0 + a%d;\n'%(n-1)+R
elif kind=='localuse':   # every statement reads an earlier local
    s=H+M+'\tint a0 = 1;\n'+''.join(f'\tint a{i} = a{i-1} + 1;\n' for i in range(1,n))+'\tr = a%d;\n'%(n-1)+R
elif kind=='funcs':
    s=H+''.join(f'int f{i}() {{ return {i}; }}\n' for i in range(n))+M+''.join(f'\tr += f{i}();\n' for i in range(n))+R
elif kind=='globals':
    s=H+''.join(f'int g{i} = {i};\n' for i in range(n))+M+'\tr = g0 + g%d;\n'%(n-1)+R
elif kind=='structs':
    s=H+''.join(f'struct S{i} {{ int v; }}\n' for i in range(n))+M+'\tS0 a = default;\n\tr = a.v;\n'+R
elif kind=='fields':
    s=H+'struct S { '+' '.join(f'int a{i};' for i in range(n))+' }\n'+M+'\tS s = default;\n\ts.a0 = 1;\n\tr = s.a0;\n'+R
elif kind=='enum':
    s=H+'enum E { '+', '.join(f'M{i}' for i in range(n))+' }\n'+M+'\tE e = E.M%d;\n\tr = (int)e;\n'%(n-1)+R
elif kind=='switch':
    s=H+M+'\tswitch (%d)\n\t{\n'%(n-1)+''.join(f'\t\tcase {i}: r = {i}; break;\n' for i in range(n))+'\t}\n'+R
elif kind=='elseif':
    s=H+M+'\tint x = 5;\n\tif (x == -1) { r = 1; }\n'+''.join(f'\telse if (x == {-i-2}) {{ r = {i}; }}\n' for i in range(n))+R
elif kind=='ifseq':
    s=H+M+'\tint x = 5;\n'+''.join(f'\tif (x == {i}) {{ r = {i}; }}\n' for i in range(n))+R
elif kind=='whileseq':
    s=H+M+''.join('\twhile (r < 0) { r += 1; }\n' for _ in range(n))+R
elif kind=='arrlit':
    s=H+M+'\tint[] v = { '+', '.join(str(i) for i in range(n))+' };\n\tr = v[0];\n'+R
elif kind=='strlit':
    s=H+M+'\tstring s = "'+'a'*n+'";\n'+R
elif kind=='strlits':
    s=H+M+''.join(f'\tstring s{i} = "lit{i}";\n' for i in range(n))+R
elif kind=='interp':
    s=H+M+'\tint x = 1;\n\tstring s = $"'+'{x}'*n+'";\n'+R
elif kind=='methods':
    s=H+'struct S { '+' '.join(f'int m{i}() {{ return {i}; }}' for i in range(n))+' }\n'+M+'\tS s = default;\n\tr = s.m0();\n'+R
elif kind=='overloads':
    s=H+''.join(f'struct T{i} {{ int v; }}\nint f(T{i} t) {{ return {i}; }}\n' for i in range(n))+M+'\tT0 t = default;\n\tr = f(t);\n'+R
elif kind=='generics':
    s=H+'struct Box<T> { T v; }\n'+''.join(f'struct T{i} {{ int v; }}\n' for i in range(n))+M+''.join(f'\tBox<T{i}> b{i} = default;\n' for i in range(n))+R
elif kind=='lambdas':
    s=H+'int apply(delegate int() cb) { return cb(); }\n'+M+''.join(f'\tr += apply(() => {i});\n' for i in range(n))+R
elif kind=='cleanups':
    s=H+M+''.join('\tint[] v%d = new int[1] finally delete;\n'%i for i in range(n))+R
elif kind=='blocks':   # sequential blocks, not nested
    s=H+M+''.join('\t{ r += 1; }\n' for _ in range(n))+R
elif kind=='namespaces':
    s=H+''.join(f'namespace N{i} {{ int f() {{ return {i}; }} }}\n' for i in range(n))+M+'\tr = N0.f();\n'+R
elif kind=='params':
    s=H+f'int f({", ".join(f"int a{i}" for i in range(n))}) {{ return a0; }}\n'+M+R
elif kind=='tryseq':
    s=H+M+''.join('\ttry { r += 1; } finally { r += 1; }\n' for _ in range(n))+R
elif kind=='doc':   # long comment
    s=H+'// '+'x'*n+'\n'+M+R

elif kind=='orchain':
    s=H+M+'\tbool b = '+' || '.join(['false']*n)+';\n\tr = b ? 1 : 0;\n'+R
elif kind=='andchain':
    s=H+M+'\tbool b = '+' && '.join(['true']*n)+';\n\tr = b ? 1 : 0;\n'+R
elif kind=='terms':
    s=H+M+'\tr = '+' + '.join(['1']*n)+';\n'+R
elif kind=='varterms':
    s=H+M+'\tint x = 1;\n\tr = '+' + '.join(['x']*n)+';\n'+R
elif kind=='assignchain':
    s=H+M+'\tint x = 0;\n\t'+' = '.join(['x']*0)+'x = '*(n-1)+'1;\n\tr = x;\n'+R
elif kind=='ternary':
    s=H+M+'\tint x = 5;\n\tr = '+''.join(f'x == {i} ? {i} : ' for i in range(n))+'0;\n'+R
elif kind=='fluent':
    s=H+'struct S { int v; S* me() { return this; } }\n'+M+'\tS a = default;\n\tS* p = &a;\n\tr = p'+'.me()'*n+'.v;\n'+R
elif kind=='memberchain':
    s=H+'struct S { S* n; int v; }\n'+M+'\tS a = default;\n\ta.n = &a;\n\tS* p = &a;\n\tr = p'+'.n'*n+'.v;\n'+R
elif kind=='hierarchy':
    s=H+'class C0 { int v; }\n'+''.join(f'class C{i}: C{i-1} {{ }}\n' for i in range(1,n))+M+'\tC%d* c = stackalloc C%d();\n\tc.v = 1;\n\tr = c.v;\n'%(n-1,n-1)+R
elif kind=='structnest':
    s=H+'struct S0 { int v; }\n'+''.join(f'struct S{i} {{ S{i-1} inner; }}\n' for i in range(1,n))+M+'\tS%d s = default;\n\tr = 1;\n'%(n-1)+R
elif kind=='callchain':
    s=H+'int f0() { return 1; }\n'+''.join(f'int f{i}() {{ return f{i-1}() + 1; }}\n' for i in range(1,n))+M+'\tr = f%d();\n'%(n-1)+R
elif kind=='ifnest':
    s=H+M+'\tint x = 1;\n'+''.join('if (x > 0)\n{\n' for _ in range(n))+'\tr += 1;\n'+'}\n'*n+R
elif kind=='arrnest':
    s=H+M+'\tr = '+'{ '*0+'1;\n'+R
open(out,'w').write(s)
```

```bash
#!/bin/bash
# usage: run.sh KIND N  (stack limited to 1 MB)
C=$BETA_ROOT/projects/camp-compiler/bin/clang-macos-x64_RELEASE/campc
H=$BETA_ROOT/tmp/p229/w/$1_$2
rm -rf $H; mkdir -p $H; cd $H
python3 ../../gen.py $1 $2 probe.camp
printf -- '--artifact exec\n--name x\nprobe.camp\n' > probe.campbuild
start=$(python3 -c 'import time;print(time.time())')
( ulimit -s 1024; perl -e 'alarm 60; exec @ARGV' $C run probe.campbuild > out.txt 2> err.txt ); rc=$?
end=$(python3 -c 'import time;print(time.time())')
printf '%-11s %6s rc=%-3s %6.1fs  %s\n' $1 $2 $rc $(python3 -c "print($end-$start)") "$(grep -E 'error' err.txt | head -1 | cut -c1-90)"
```

## Appendix B. Static recursion scan

`tmp/p229/scc.py MODULE...` (run from `projects/camp-compiler/modules`): a name-based call graph over
`src/*.camp` with Tarjan strongly connected components. About 80 lines; regenerate it if needed, it is
approximate by design.
