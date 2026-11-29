# B10. Debugging, Packages, Native Artifacts, and Public Clients

Status: implementation segment 10 of 11, in four sub-segments (rewritten by
owner decision, 2026-11-19; the previous B10 plan is in `superseded/`)  
Depends on: B9  
Canonical references: compiler Sections 10–18 and 20; program Sections 9–13
and gate P4; Waystone Sections 10–15

## Segment outcome

On top of the day-to-day compiler of B9, B10 adds everything the full product
needs before self-hosting:

- debugging and coverage;
- packages;
- native artifacts through generated C and portable C99 source delivery;
- public clients and the frozen v1 compiler API.

## Sub-segments

B10D and B10P run in that order. B10N runs beside them, and only its
package-dependent parts wait for B10P (owner decision, 2026-11-25).
B10F follows all three. Each has its own plan, its own gate and its own B0
table.

| Sub-segment | Plan | Result |
|---|---|---|
| B10D | `B10D-debugging-and-coverage.md` | Coverage, `campc cover`, the source debugger, evaluation and edit-run, the DAP adapter, and the debug and cover CodeLens |
| B10P | `B10P-packages.md` | Package vocabulary, consumption and restore, packing and publishing, Ext libraries as packages, one argument grammar, and the language server over packages |
| B10N | `B10N-native-artifacts.md` | Shared lowering, one C source tree, native toolchain profiles and publication, portable C99 delivery, companions, generated declarations and static embedding |
| B10F | `B10F-clients-freeze-and-hardening.md` | The C# wrapper, the legacy IDE and resource profiles, language-server features beyond parity, the v1 API and ABI freeze, hardening, and the advanced-product gate |

## Owner decisions

The B9 owner decisions bind all four sub-segments. In particular:

1. **Every `.wir` is portable** (B9 owner decision 1, quoted there). Nothing
   in B10 asks `campc build` for target-specific output.
   - B10N takes portable WIR. One generated C tree keeps target conditions
     and symbolic layout until the C compiler selects a target.
   - B10P packages portable WIR.
   - B10D debugs and measures coverage of the portable program as it was
     materialized at startup.

   The B9 portability checks PC-1 to PC-4 stay passing in every sub-segment.
2. **Testing.** Platform-independent tests run on macOS only, and Windows and
   WSL get builds. B10N, and the ABI-specific stages of B10F, name the
   platform tests they need, stage by stage.
3. **Packages are separate from native publication.** Package publication and
   native artifact publication are different operations, with unambiguous API
   and command-line vocabulary.
4. **One pipeline.** Coverage and debug instrumentation use the ordinary
   lowering, WIR and runtime path; there is no second compiler pipeline.
5. **Extensions own the target-specific work.** Waystone extensions own native
   legalization, objects, tools, linking and target-specific publication.
   Camp supplies portable WIR and orchestration.
6. **No hand-written C API.** Generated C declarations are a projection of
   natural Camp exports, never a separately maintained API.
7. **Thin front ends.** Front ends stay thin clients of one compiler service.

## Entry requirements

- The B9 gate is checked in B0.
- The compiler API may evolve until B10F.4, which freezes the v1 surface after
  package, debug, coverage, AOT and publication result shapes exist.

## Segment gate

B11 may start only after all four sub-segment gates are checked in B0. Then
B0's "B10 segment gate complete" box is checked. A developer can then:

- publish and restore portable packages;
- collect coverage;
- interpret and debug without a C compiler through direct APIs or DAP;
- create supported native artifacts through generated C and deliver the
  same portable C99 source tree;
- call the compiler through natural Camp exports, generated C declarations
  and the managed wrapper.

These capabilities are layered on B9's day-to-day toolchain. None of them is
a prerequisite for ordinary development.
