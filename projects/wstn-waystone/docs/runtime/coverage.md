# Instruction coverage

A loaded module can count how often each of its instructions runs. Counting
adds no instructions to the image and never changes a program's result; it is
one extra check in the interpreter loop while counting is enabled.

`WirLoadedModule.enableCoverage()` allocates one `WirRuntimeCoverageCounter`
per instruction of the module's code section. It returns `BUSY` while an
execution is running, and keeps the existing counts when called twice.
`copyCoverage()` reads the counters of one function in instruction order, and
`resetCoverage()` zeroes all of them.

Each counter holds two values:

- `hits`: how often the interpreter entered the instruction;
- `jumped`: how often the instruction was followed by an instruction other
  than the next one of the same function. For a conditional branch this is the
  taken count, and `hits - jumped` is the not-taken count. A call, a return, a
  resume after a pause or yield, and the first instruction of a frame do not
  count as jumps.

A copied counter also carries two flags the stored counters never hold: `branch` marks a compare-and-branch
instruction (`BR_ZERO` to `BR_LE_U`; a `SWITCH` has several outcomes and is not one), and `inactive` marks an
instruction that the selected target and configuration facts left out, because its function or its block is inactive.
An inactive instruction never runs and belongs in no coverage denominator; the image still holds it, since a `.wir`
is portable.

Both values stop at the largest 32-bit value instead of wrapping, so merging
the counters of several runs gives the same result in any order.

Only the module's own generation is counted. After a compatible replacement,
instructions of a replaced function version that came from a candidate module
have no counters; the counters of the original generation stay readable.
