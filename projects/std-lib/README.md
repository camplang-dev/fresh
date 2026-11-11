# Beta Standard Library

This is beta's copy of the standard library. The bootstrap compiler's copy
remains the authoritative source while beta is under development. No beta build
file or source may resolve into the bootstrap's repository at build time.

`src/` contains the library source and `tests/` contains its `@test` suite.
`std-lib.campbuild` is the library's build file.

## Current state

The copy was imported from the bootstrap's library and is recorded in
`../../journals/provenance/source-files.tsv`. It still contains the C helper
sources as tracked migration inputs. The beta compiler does not compile this
copy yet; the beta compiler itself is built against the bootstrap's bundled
library.

## Segment B8

Segment B8 (`../../journals/plans/B8-standard-library-and-sponsored-packages.md`)
changes how this directory is maintained:

- The bootstrap's library is rewritten without C before B8 starts. The Camp
  sources, tests, and main build file become a shared set that both compilers
  compile unchanged.
- A synchronization tool keeps this directory's shared set byte-identical to
  the one in a bootstrap installation. The tool takes the source location as a
  parameter; no path to a bootstrap checkout is committed. Synchronized files
  are not edited by hand.
- `std-beta.campbuild`, which only beta holds, carries beta's flag formulas and
  native `--import` mappings.
- The C sources and headers leave this directory, and the provenance ledger's
  entries for the library are replaced by the synchronization stamp.

Update this README when B8.2 lands so that it describes the resulting layout.
