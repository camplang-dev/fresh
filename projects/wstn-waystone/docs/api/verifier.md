# WIR structural verification

The public verification entry point is `verifyWirImage`. It accepts immutable
image bytes, performs the container reader's bounds, checksum, overlap, and
addressability checks, and only then verifies sections one at a time. The
validated internal view is not publicly constructible as a verified image.

Container reading alone does not re-hash contents by default. `verifyWirImage`, `verifyWirImageWithFacts`
and the view-taking verifier entry points explicitly check the stored content hash as well as WIR semantics.
An embedding runtime verifies by default and exposes an opt-out for caller-trusted inputs. Camp requests
verification at explicit admission boundaries (`--verify`, package intake and compiler verification tests),
and retains a successful check with its immutable capture.

Verification retains only its fixed 32-entry diagnostic list and the current
section or function partition. It does not copy code, strings, or metadata into
declaration graphs. A diagnostic identifies a stable code and image byte offset;
when known it also identifies the section and record, function, or instruction.
