# WIR structural verification

The public verification entry point is `verifyWirImage`. It accepts immutable
image bytes, performs the container reader's bounds, checksum, overlap, and
addressability checks, and only then verifies sections one at a time. The
validated internal view is not publicly constructible as a verified image.

Verification retains only its fixed 32-entry diagnostic list and the current
section or function partition. It does not copy code, strings, or metadata into
declaration graphs. A diagnostic identifies a stable code and image byte offset;
when known it also identifies the section and record, function, or instruction.

The deterministic hostile-input suite executes 4,096 single-bit mutations of a
valid executable image. It is a fixed regression budget rather than a claim of
exhaustive fuzzing. Platform lanes run the same budget, and a failure is any
crash, hang, diagnostic-capacity violation, test-runner failure, or memory-tool
failure where the lane supplies one.
