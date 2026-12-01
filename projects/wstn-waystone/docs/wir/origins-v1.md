# Source files and declaration origins v1

A WIR image can say which source file and which module produced each type,
global and function. The facility is language-neutral: Camp, WIRS and the C99
frontend fill it the same way, and a consumer such as the C emitter reads it
without knowing the source language. It is optional, and an image without it is
complete.

Two sections carry it. `FILES` lists the source files. `ORIGINS` points
entities at them.

## `FILES` (kind 2)

`FILES` is an ordinary section: no feature bit, flags zero. Its records are
eight bytes:

| Offset | Width | Meaning |
|---:|---:|---|
| 0 | 4 | `STRINGS` ID of the file's path (one-based) |
| 4 | 4 | reserved; zero in v1, kept for a checksum |

File IDs are one-based record ordinals. `DEBUG_LINES` names files by the same
IDs, so the table gives them a meaning: when an image has `FILES`, a debug line
names one of its files, or zero for none. An image without `FILES` leaves the
debug-line file numbers unchecked. For a native import prototype, a row at
PC zero identifies the declaration's position for diagnostics. The prototype
has no executable instructions.

### Paths

A path is relative to the image's project root, the directory of its root build
file. It never contains the name of the directory the project was checked out
in, so the same project built from two checkouts with different directory names
gives byte-identical images. A path is normalized:

- it uses `/` as the separator, never `\`;
- it has no `.` segment and no empty segment, so no `//` and no trailing `/`;
- it is not absolute, so no leading `/` and no drive letter;
- a `..` segment may only form a leading run, as in `../lib/util.camp`. A
  source outside the project root keeps its file, so its debug lines keep a
  table. A `..` after a named segment is never valid.

The verifier rejects any other spelling, a missing string, and a non-zero
reserved word. A consumer that writes the files to disk, as the C emitter does,
maps a leading `../` run to a directory of its own tree; that mapping is the
consumer's, not part of this format.

## `ORIGINS` (kind 33)

`ORIGINS` is a new optional section: no feature bit, flags
`OPTIONAL_UNKNOWN_IGNORABLE`, neither debug nor semantic. A reader that does not
know the kind skips it, and the container's minor version does not change.
Records are 16 bytes, sorted by `(entity kind, entity ID)` and unique:

| Offset | Width | Meaning |
|---:|---:|---|
| 0 | 4 | entity kind: 1 type, 2 global, 3 function |
| 4 | 4 | entity ID, one-based, in that kind's table |
| 8 | 4 | `FILES` file ID, or 0 for none |
| 12 | 4 | `STRINGS` ID of the producing module's name, or 0 for none |

An entity with no origin has no record. There is one spelling of "none": a
record whose file and module are both zero is invalid. A record with a module
and file zero is valid, for an entity the module made without a source file.
Generic instances and compiler-made helpers need no record.

The verifier rejects:

- an entity kind other than 1, 2 or 3;
- an entity ID that is zero or beyond the kind's table;
- a file ID beyond `FILES` (so any file ID in an image with no `FILES`);
- a module string the image lacks;
- rows that are unsorted or repeat an entity.

## Profiles and materialization

Every profile keeps both sections, including portable packages and
`AOT_PUBLICATION_V1`. Materialization keeps the source image's entity IDs and
rewrites no image, so a selected function's origin is the record the portable
image holds for the same ID. `AOT_PUBLICATION_V1` drops debug mappings, not
origins. `findWirMaterializedFunctionOrigin` reads the origin of a function a
materialization selected.

## Reading and writing

- The emitter: `addSourceFile(path)` returns a file ID, one per distinct path.
  `setOrigin(kind, entity, file, module)` records an origin, in ascending
  `(kind, entity)` order: types, then globals, then functions.
- The reader: `wirSourceFileCount`, `findWirSourceFilePath`, `wirOriginCount`,
  `wirOriginAt` and `findWirOrigin`.
- WIRS: `file "path"` declares a source file, and
  `origin name [file "path"] [module "name"]` gives a type, global or function
  its origin. See [WIRS syntax](../wirs/syntax.md).
- Camp writes the file table and origins for the images it produces, with each
  path relative to the root build file's directory.
