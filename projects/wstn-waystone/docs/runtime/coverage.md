# Instruction coverage

A loaded module can count how often each of its instructions runs. Counting
adds no instructions to the image and never changes a program's result.

`WirLoadedModule.enableCoverage()` allocates counters for the original code
and for each replacement generation with an installed function. It returns
`BUSY` while an execution is running and keeps the existing counts when called
twice. `resetCoverage()` zeroes the loaded module's counts across generations.

Each counter holds two values:

- `hits`: how often the interpreter entered the instruction;
- `jumped`: how often the instruction was followed by an instruction other
  than the next one of the same function. For a conditional branch this is the
  taken count, and `hits - jumped` is the not-taken count. A call, a return, a
  resume after a pause or yield, and the first instruction of a frame do not
  count as jumps.

A counter also carries instruction metadata. `branch` marks compare-and-branch
instructions from `BR_ZERO` through `BR_LE_U`. A `SWITCH` reports its individual
outcomes. `inactive` marks an instruction in a function or block excluded by
the selected target and configuration facts. Exclude inactive instructions
from the coverage denominator.

Both values stop at the largest 32-bit value instead of wrapping, so merging
the counters of several runs gives the same result in any order.

A compatible replacement starts a new set of counters for the versions it
installs. A frame counts against the generation of the version it executes,
including when it resumes after another replacement. The loaded module keeps
these counters until it closes. Executing or resetting the candidate module
has its own effect on the candidate's counters.

`copyCoverage()` and `copySwitchCoverage()` read the original generation.
`copyGenerationCoverage()` and `copyGenerationSwitchCoverage()` read the
specified generation. Use the generation reported by the replacement or
execution event. A generation that was superseded before coverage was enabled
may have no data and returns `UNKNOWN_GENERATION`.
