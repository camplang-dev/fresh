# B2. WIR Container and Metadata-Table Foundation

Status: implementation segment 2 of 11  
Depends on: B1  
Canonical references: Waystone Sections 5–7, 12, 15–17; program P1/P3 metadata
contracts

## Segment outcome

Deliver a deterministic, resource-bounded WIR reader/writer/verifier and the
language-neutral metadata-table facility, including mapped/buffered access,
metadata-only files, generic JSON export, and lossless WIRS round trips. Camp
metadata schemas are not defined here.

## B2.1 — Freeze container compatibility and ID contracts

Work:

- Specify major/minor/features, section directory, hashes, preservation,
  artifact roles, limits, 32-bit entity IDs, and 64-bit outer offsets.
- Create canonical byte fixtures and compatibility matrix.

Tests: offline golden/malformed fixtures on macOS; byte decoding smoke on Windows
and Linux because integer/packing portability is directly affected.

Completion criteria:

- [x] The WIR specification assigns exact bytes and compatibility behavior to
  every existing and planned standard section/feature used through B2.
- [x] Golden fixtures cover minimum image, unknown optional section, unknown
  required feature, large outer offset, null/reserved IDs, and checksum failure.
- [x] Reader compatibility tests produce the documented accept/reject result for
  every matrix cell.
- [x] No public/entity/runtime ID added by B2 exceeds 32 bits.
- [x] A commit with trailer `Beta-Stage: B2.1` is reachable from `HEAD`.

## B2.2 — Deterministic bounded writer

Work:

- Implement preflight sizing, segmented immutable inputs, seekable/streaming
  sinks, deterministic IDs/order/alignment/padding/hashes, and spill support.

Tests: writer unit/golden and forced-small-budget tests on macOS; deterministic
byte comparison on Windows/Linux.

Completion criteria:

- [x] Repeating emission of the same logical fixture 20 times produces one
  byte-identical hash on all three platforms.
- [x] A fixture larger than the configured memory budget emits successfully via
  segments/spill without a second complete image buffer.
- [x] Injected sink failure leaves no committed partial destination.
- [x] Writer telemetry reports peak scratch/spill bytes within the fixture's
  declared limit.
- [x] A commit with trailer `Beta-Stage: B2.2` is reachable from `HEAD`.

## B2.3 — Immutable mapped and buffered reader

Work:

- Implement borrowed views over caller-owned bytes, optional memory mapping,
  bounded buffered/windowed access, overflow-safe section/table lookup, and
  explicit unsupported-size results on 32-bit hosts.

Tests: mapped/buffered equivalence on macOS, Windows, and Linux; simulated
32-bit address ceiling.

Completion criteria:

- [x] The same image/query corpus returns identical records through mapped and
  buffered readers on all three platforms.
- [x] Borrowed views are invalidated only by documented owner release and never
  allocate a row/object copy per access.
- [x] Every offset+length arithmetic overflow fixture is rejected before memory
  access.
- [x] A simulated unaddressable image returns `RESOURCE_LIMIT`/documented status
  rather than truncating an offset or allocation.
- [x] A commit with trailer `Beta-Stage: B2.3` is reachable from `HEAD`.

## B2.4 — Structural verifier and hostile input

Work:

- Verify directory/section bounds, IDs/references, record sizes, UTF-8, control
  structures available at this point, limits, and diagnostic locations.
- Add fuzz and mutation harnesses.

Tests: focused verifier/fuzzer locally; bounded deterministic malformed corpus on
Windows/Linux insurance lanes.

Completion criteria:

- [x] Every malformed fixture has a stable diagnostic code plus image offset and
  section/entity context where applicable.
- [x] Fuzzing executes the approved case/time budget with zero crash, hang,
  sanitizer failure, or out-of-budget allocation.
- [x] Verification can operate section/partition-wise without loading all code
  and metadata simultaneously.
- [x] Verified status cannot be forged by bypassing a required section check in
  any public reader path.
- [x] A commit with trailer `Beta-Stage: B2.4` is reachable from `HEAD`.

## B2.5 — Metadata set, schema, table, and row encoding

Work:

- Implement `METADATA_TABLES`, set directory, schema versions, table/column
  descriptors, null bitmaps, row storage, string heap, and primitive columns:
  string, bool, byte, short/int/long signed/unsigned forms, double, and IDs.
- Use required `STRING32` references in v1 and reserve—without accepting as an
  emitted v1 form—`STRING16`; use per-row null bitmaps with zero also serving as
  the null reference where the reference contract permits it.
- Keep the facility language neutral and non-relational.

Tests: byte fixtures for every primitive/null/key width; mapped multi-column row
reads and malformed schemas.

Completion criteria:

- [x] The specification and code agree byte-for-byte for every supported column
  primitive, alignment rule, null representation, and 16-/32-bit table key.
- [x] A mapped query reads selected columns from a row without recreating the
  table or allocating producer-language objects.
- [x] Duplicate set/table/column IDs, invalid widths, truncated rows, invalid
  strings, and illegal nulls fail with distinct stable diagnostics.
- [x] A non-Camp sample schema assembles and can be queried generically.
- [x] A commit with trailer `Beta-Stage: B2.5` is reachable from `HEAD`.

## B2.6 — References and sorted indexes

Work:

- Implement typed table `REF16`/`REF32`, standard-entity `WIR_REF32`, null/range
  validation, sorted unique/nonunique indexes, string ordering, and prehashed
  collision resolution. Defer generic hash-table layout.

Tests: referential integrity and index query golden/malformed suites; large
association-table memory measurement.

Completion criteria:

- [x] Every reference declares its target set/table or standard WIR entity
  domain and verifier rejects wrong-domain, out-of-range, and invalid-null rows.
- [x] Unique/nonunique composite indexes return exactly the expected ordered row
  IDs for duplicates, nulls, strings, and hash collisions.
- [x] Index queries use bounded logarithmic search and no full-table copy; the
  benchmark records comparison counts and allocations.
- [x] There is no query language, transaction, join engine, mutable row API, or
  automatic graph expansion in the public surface.
- [x] A commit with trailer `Beta-Stage: B2.6` is reachable from `HEAD`.

## B2.7 — Preservation and metadata-only images

Work:

- Preserve unknown optional metadata sets/columns/indexes, define required-set
  failure behavior, and emit/verify metadata-only interface images.

Tests: unknown-schema round trip, metadata-only and mixed-image corpus.

Completion criteria:

- [x] Read→preserve→write retains every byte/semantic record required by the
  preservation policy for an unknown producer schema.
- [x] Unknown required schema/version fails before an image is treated as a
  valid dependency; unknown preservable optional data survives.
- [x] Metadata-only images are explicitly identified and accepted without fake
  functions/code sections.
- [x] Executable images can carry at least two named metadata sets without ID or
  string-heap collision.
- [x] A commit with trailer `Beta-Stage: B2.7` is reachable from `HEAD`.

## B2.8 — Generic streaming JSON export

Work:

- Export selected sets/tables/rows with reference-follow/expand policy, stable
  names/IDs, lossless scalar encoding, cycle/depth/row/output bounds, and streams.
- Specify canonical lossless JSON sufficiently for inspection/round-trip design,
  but record JSON import as deferred until a concrete editing workflow requires
  it; no importer is implemented merely for symmetry.

Tests: canonical JSON goldens, deep/cyclic references, large output budget,
unknown schema.

Completion criteria:

- [x] Export can select a schema/table, choose references to leave as IDs or
  expand, and cap depth/rows/output with explicit incomplete status.
- [x] Every primitive, null, `REF16/32`, and `WIR_REF32` has a documented
  lossless JSON representation.
- [x] Export of the large fixture writes incrementally and stays below its memory
  budget; no large `prep`/in-memory string result exists.
- [x] A schema-ignorant consumer parses the exported non-Camp fixture and obtains
  the expected values/references.
- [x] A commit with trailer `Beta-Stage: B2.8` is reachable from `HEAD`.

## B2.9 — Lossless WIRS representation

Work:

- Add standard WIR and generic metadata set/schema/table/column/row/reference/
  index syntax, explicit IDs, canonical formatting, attachments/resources, and
  unknown-schema round trip.

Tests: WIR→WIRS→WIR semantic/ID/reference round trip, parser diagnostics,
canonical text stability.

Completion criteria:

- [x] Every released B2 WIR/metadata feature has a documented WIRS spelling or
  an approved explicit non-textual attachment representation.
- [x] The full conformance image survives WIR→WIRS→WIR with equivalent sections,
  schemas, rows, IDs, references, indexes, and verification result.
- [x] Canonical disassembly repeated twice is byte-identical text.
- [x] Malformed WIRS diagnostics identify file/span/directive and expected form.
- [x] A commit with trailer `Beta-Stage: B2.9` is reachable from `HEAD`.

## B2.10 — Initial CLI and format gate

Work:

- Expose assemble, disassemble, verify, inspect, and metadata-json commands over
  callable library APIs; complete README/spec/examples; perform debt review and
  accepted refactors.

Tests: complete B2 golden/malformed/round-trip/resource suite on macOS, Windows,
and Linux; CLI archive-style smoke.

Completion criteria:

- [x] CLI help, exit codes, stdout/stderr ownership, no-clobber behavior, and
  atomic output match documented goldens on all three platforms.
- [x] All `WIR.*` and `META.*` criteria assigned through B2 have evidence and no
  open duplicate/missing criterion.
- [x] B2 full suite passes on all three platforms with zero unexpected skips or
  `.actual.*` files.
- [x] Accepted B2 refactorings are implemented/tested; deferrals contain the
  canonical accounting fields.
- [x] A commit with trailer `Beta-Stage: B2.10` is reachable from `HEAD`.

## Segment gate and hands-on result

- [x] **B2 segment gate complete.**

You should be able to create `tmp/B2/person.wirs` containing a small function and
an arbitrary metadata table, then run:

```sh
projects/wstn-waystone/bin/waystone assemble tmp/B2/person.wirs -o tmp/B2/person.wir
projects/wstn-waystone/bin/waystone verify tmp/B2/person.wir
projects/wstn-waystone/bin/waystone inspect-metadata tmp/B2/person.wir
projects/wstn-waystone/bin/waystone metadata-json tmp/B2/person.wir --set 7
projects/wstn-waystone/bin/waystone disassemble tmp/B2/person.wir -o tmp/B2/person.roundtrip.wirs
```

The WIR should verify, JSON should contain the table values, and reassembly of
the disassembly should pass semantic/ID/reference equivalence. Metadata-only
`.wir` fixtures and B2 format/spec/README files should also be present.
