# `void[]`: an opaque array

Status: bootstrap done (BUG-544, `dev/` commit `2abba938`); beta and the projection done 2026-11-09 (Phase 6c of `CAMP_SOURCE_PROJECTION_PLAN.md`). Goldens 04-1-44 and 04-1-45 added 2026-11-09. `void[]` as a generic argument is valid (owner ruling 2026-11-09); beta accepts it, the bootstrap rejects it until BUG-546 is fixed (tix 88f7 adds the golden). X16 is tix c0a0.
Origin: Source projection G45 (`CAMP_SOURCE_PROJECTION_PLAN.md`). A hidden `void<V>[]` has no source spelling.
Removal trigger: fold into semantics 02 and 11 and the language document, then delete this file.

## Semantics

`void[]` is a pointer and an element count, with an unknown element size. It is valid wherever `T[]` is: parameter
(`in` too), result, field, local, optional, `const`. It is a valid generic argument, stored erased as `void<void[]>` like any array (the plain `void` is not one). The bootstrap rejects it until BUG-546.

- **Allowed:** pass, return, store, `.length`, `.elements`, array equality `a == b`, and conversions below. (`T[] == null` is
  not valid for any array and is unchanged.)
- **Rejected, with a cause-specific error:** `v[i]`, `&v[i]`, `v[a..b]`, `new void[n]`, `foreach`, and anything else
  that needs the element size. (Indexing and slicing multiply by the stride; there is none.)
- **Conversion in (implicit):** `T[]` to `void[]` and `void<V>[]` to `void[]`: same pointer, same count, like
  `T*` to `void*`.
- **Conversion out (explicit):** `(T[])v` and `(void<V>[])v` reinterpret pointer and count. The caster states the
  element type; nothing checks it. Only a cast from `void[]` is allowed; other array casts that change the element
  type stay errors.
- **C view and metadata:** unchanged: a pointer plus a `nuint` length (semantics 11). The source projection prints
  `void[]` for a hidden `void<V>[]`.

## Probes (2026-11-08, `beta/tmp/p190/run.sh`)

| Case | Bootstrap | Beta |
|---|---|---|
| `void[]` as parameter, result, field, local, `in`, optional, `const` | accepted | rejected (`EXPANDABLE_ARRAY_ELEMENT`, `camp_type_bind.camp:808`; reported as a signature or type diagnostic) |
| `.length` | accepted | rejected with the type |
| `v[0]`, `&v[1]`, `v[1..2]`, `new void[4]` | **accepted; `build` exits 0** (should be errors) | rejected with the type |
| `int[]` or `void<int>[]` to `void[]` | error: cannot convert | rejected with the type |
| `(int[])v`, `(void<int>[])v` | error: array casts cannot change element type | rejected with the type |
| `void[]` as a generic argument | error: no-value `void` (BUG-544 era); now "Opaque void[] is not a generic type argument", to be removed by BUG-546 | rejected with the type (accepted since 2026-11-09) |

The bootstrap's accepted element operations lower to byte-stride C (`&v[1]`, `sizeof(void) * 4`), `foreach` lowers to an
`int x = <void>` that only the C compiler rejects, and optional forwarding (`&o.value[0]`, `o[0];`) is accepted too.
Filed as bootstrap BUG-544 (full change list).

## Work

1. **Bootstrap** (`dev/`): keep accepting the type; add the rejection errors; add the in-conversion and the cast out;
   update semantics 02, 06 and 11 and the language document. Goldens: one error golden for the rejected operations,
   one output golden for pass, `.length`, convert in, cast out and use.
2. **Beta:** accept exactly `void` as an array element in `semanticBindChildType`'s array case (other expandable
   elements stay errors); add the same rejections, conversions and cast; lower to pointer plus count (the hidden
   `void<V>[]` ABI already does). The goldens from step 1 run unchanged through beta.
3. **Projection:** print `void[]` for a hidden `void<V>[]`; delete the unspelled special case in the array branch of
   `campSourceType`; add the parameter to golden 24-3-13; close G45.

New golden IDs need approval; ask when step 1 starts.
