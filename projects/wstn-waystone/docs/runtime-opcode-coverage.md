# Runtime Opcode Coverage

Status: B4.3 committed interpreter contract

This document ties every opcode currently executed by [wstn-runtime] to its WIR
specification entry and to maintained success and invalid-input fixtures. An
opcode is not part of the interpreter contract merely because it is reserved in
[WirOpcode]; it enters this table when the runtime dispatcher implements it.

Malformed static operands are rejected by [wstn-verify] before execution.
Runtime-invalid values are tested with checked register and memory modes. Some
instructions, such as [NOP], have no runtime input that can be invalid; their
invalid fixture therefore exercises malformed encoded operands or surrounding
control flow in the verifier.

## Coverage matrix

| Implemented opcodes | Specification | Success fixture | Invalid-input fixture |
|---|---|---|---|
| `NOP`, `MOV`, `ZERO`, `UNDEF`, `LDI16` | 23.1–23.5 | `wirRuntimeExecutesSimpleAndControlOpcodeFamilies` | `wirVerifierChecksRegisterRanges`; `wirRuntimeCheckedRegistersTrapOnUninitializedRead` |
| `LOAD.BC` | 23.7 | `wirRuntimeLoadsBoundConstant` | `wirVerifierChecksRegisterRanges` and binder constant validation |
| `ADDR.LOCAL`, `ADDR.GLOBAL`, `ADDR.RODATA`, `ADDR.FUNC` | 23.8 | `wirRuntimeExecutesAddressAndSizedMemoryOpcodes`, `wirRuntimeAllocatesRodataAndInitializesGlobals`, `wirRuntimeRunsIndirectCallThroughFunctionAddress` | `wirVerifierChecksRegisterRanges`; loader/binder ID validation |
| `STACK.MARK`, `STACK.RESET`, `ALLOCA.BYTES`, `ALLOCA.TYPE` | 23.9–23.11 | `wirRuntimeRunsDynamicStackAllocation`, `wirRuntimeExecutesObjectAndOverlappingMemoryOpcodes` | `wirRuntimeRejectsInvalidStackOperations`, `wirRuntimeCheckedMemoryReportsBoundsTrap`; binder type-ID validation |
| `LOAD`, `STORE`, `LOAD.X`, `STORE.X` | 24.1–24.3 | `wirRuntimeRunsDynamicStackAllocation`, `wirRuntimeExecutesAddressAndSizedMemoryOpcodes`, `wirRuntimeExecutesObjectAndOverlappingMemoryOpcodes` | `wirRuntimeCheckedMemoryReportsBoundsTrap`, `wirRuntimeTrapsUseAfterDynamicLifetimeEnd` |
| `ADDR.FIELD`, `LOAD.FIELD`, `STORE.FIELD` | 24.5–24.6 | `wirRuntimeExecutesAddressAndSizedMemoryOpcodes`, `wirRuntimeUpdatesStructureFields` | `wirRuntimeCheckedMemoryReportsBoundsTrap`; binder field-ID validation |
| `LOAD.GLOBAL`, `STORE.GLOBAL`, `LOAD.LOCAL`, `STORE.LOCAL` | 24.9 | `wirRuntimeRunsLocalGlobalAndSwitchSubset`, `wirRuntimeExecutesAddressAndSizedMemoryOpcodes` | `wirVerifierChecksRegisterRanges`; loader/binder object-ID validation |
| `OBJECT.COPY`, `OBJECT.ZERO` | 24.10–24.11 | `wirRuntimeExecutesObjectAndOverlappingMemoryOpcodes` | `wirRuntimeCheckedMemoryReportsBoundsTrap`, `wirRuntimeTrapsUseAfterDynamicLifetimeEnd` |
| `MEMCPY`, `MEMMOVE`, `MEMSET` | 24.12 | `wirRuntimeRunsRawMemoryOperations`, `wirRuntimeExecutesObjectAndOverlappingMemoryOpcodes` | `wirRuntimeCheckedMemoryReportsBoundsTrap`, `wirRuntimeTrapsUseAfterDynamicLifetimeEnd` |
| `ADD.S`, `ADD.W`, `SUB.S`, `SUB.W`, `MUL.S`, `MUL.W` | 25.1–25.2 | `wirRuntimeExecutesEveryIntegerArithmeticOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands` |
| `DIV.S`, `DIV.U`, `REM.S`, `REM.U` | 25.3 | `wirRuntimeExecutesEveryIntegerArithmeticOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands`, `wirRuntimeReportsDistinctArithmeticAndConversionTraps` |
| `NEG.S`, `NEG.W` | 25.4 | `wirRuntimeExecutesEveryIntegerArithmeticOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands` |
| `AND`, `OR`, `XOR`, `NOT` | 25.5 | `wirRuntimeExecutesEveryIntegerArithmeticOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands` |
| `SHL.S`, `SHL.W`, `SHR.S`, `SHR.U` | 25.6 | `wirRuntimeExecutesEveryIntegerArithmeticOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands` |
| `ADDI.S`, `ADDI.W` | 25.7 | `wirRuntimeExecutesEveryIntegerArithmeticOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands`; verifier immediate/register classification tests |
| `CMP.EQ`, `CMP.NE`, `CMP.LT.S`, `CMP.LE.S`, `CMP.LT.U`, `CMP.LE.U` | 25.8 | `wirRuntimeExecutesEveryIntegerArithmeticOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands` |
| `TOBOOL` | 25.9 | `wirRuntimeExecutesEveryIntegerArithmeticOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands` |
| `FADD`, `FSUB`, `FMUL`, `FDIV`, `FNEG`, `FCMP.EQ`, `FCMP.NE`, `FCMP.LT`, `FCMP.LE` | 26.1–26.3 | `wirRuntimeExecutesEveryFloatingOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands` |
| `ITOF.S`, `ITOF.U`, `FTOI.S`, `FTOI.U`, `FEXT`, `FTRUNC` | 27.2–27.3 | `wirRuntimeRunsFloatingArithmeticAndConversions`, `wirRuntimeExecutesEveryFloatingOpcode` | `wirRuntimeCheckedArithmeticRejectsUndefinedOperands`, `wirRuntimeReportsDistinctArithmeticAndConversionTraps` |
| `JMP`, `BR.ZERO`, `BR.NONZERO`, `SWITCH` | 29.1–29.4 | `wirRuntimeRunsArithmeticAndBranch`, `wirRuntimeExecutesSimpleAndControlOpcodeFamilies`, `wirRuntimeRunsHandAuthoredSwitchGroup` | `wirVerifierChecksBranchTargetsAndFalloff`, `wirVerifierChecksConditionalBranchAndCRegister` |
| `TRAP`, `UNREACHABLE` | 29.6–29.7 | `wirRuntimeTrapOpcodesHaveStableInstructionLocations` | The same fixture verifies the specified trap result and location; malformed operands are covered by verifier tests. |
| `CALL.D`, `CALL.I` | 30.1–30.3 | `wirRuntimeRunsDirectCall`, `wirRuntimeRunsIndirectCallThroughFunctionAddress` | `wirRuntimeTrapsIndirectCallSignatureMismatch`, `wirRuntimeReportsUnresolvedNativeImportWithoutResolver` |
| `RET`, `RET.VOID`, `RET.OBJECT` | 30.6–30.8 | `wirRuntimeRunsScalarReturn`, `wirRuntimeExecutesVoidReturnOpcode`, `wirRuntimeRunsAggregateCallAndReturn` | `wirRuntimeCheckedRegistersTrapOnUninitializedRead`; verifier function-shape tests |
| `DEBUG.TRAP`, `LIFETIME.BEGIN`, `LIFETIME.END` | 31.1–31.2 | `wirRuntimeTrapOpcodesHaveStableInstructionLocations`, `wirRuntimeRunsDynamicStackAllocation` | `wirRuntimeTrapsUseAfterDynamicLifetimeEnd`; verifier operand tests |

## Stable B4.3 smoke results

The cross-host smoke contract is deliberately small and deterministic:

- integer arithmetic returns the exact values asserted by
  `wirRuntimeExecutesEveryIntegerArithmeticOpcode`;
- floating arithmetic and conversions return the exact integral goldens in
  `wirRuntimeExecutesEveryFloatingOpcode`;
- address, field, local, global, sized-load, and sized-store operations return
  `17` in `wirRuntimeExecutesAddressAndSizedMemoryOpcodes`;
- aggregate/object allocation, copy, overlapping move, and memory access return
  `0x1234` in `wirRuntimeExecutesObjectAndOverlappingMemoryOpcodes`; and
- the control-flow smoke returns `42` in
  `wirRuntimeExecutesSimpleAndControlOpcodeFamilies`.

The implementation uses an explicit interpreter frame array as described by
specification sections 33.7 and 33.10. The public execution limit is clamped to
[WIR_RUNTIME_MAX_FRAME_COUNT], so a request for 100,000 recursive frames traps
at the configured runtime limit without consuming the host call stack.

## Maintenance check

When an opcode handler is added or removed, update this matrix in the same
change. Reviewers can enumerate the dispatcher symbols with:

```sh
rg -o 'WirOpcode\.[A-Z0-9_]+' \
  modules/wstn-runtime/src/wir_runtime.camp | sort -u
```

The resulting set must be represented in the matrix above, and its named tests
must pass before the runtime change is accepted.
