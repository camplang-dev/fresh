# wstn-metadata

`wstn-metadata` implements Waystone's language-neutral metadata-table storage,
borrowed views, structural verification, typed references, and sorted indexes.
It also provides bounded schema-neutral streaming JSON output. It directly
includes `wstn-core`, `wstn-read`, `wstn-write`, and `wstn-verify`.

Source is under `src/`, tests are under `tests/`, and generated output is kept
under ignored `bin/`. The module owns physical storage only; producer-specific
schema meaning remains outside Waystone.
