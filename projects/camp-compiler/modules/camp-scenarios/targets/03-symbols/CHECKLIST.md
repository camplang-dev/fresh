# Native symbols selected by a target fact — `targets/03-symbols/`

- [x] **targets-03-01-configuredSymbolInterface** — A `@symbol` whose value a target fact chooses between stays as written in the interface of its module, so a module that references it binds the native name for its own target (tix 3a56). The plain `@symbol("name")` form projects as written. The library forwards exported externs with multiple target-selected names, including two facts in one attribute and a `void` extern selected by a separate fact (tix 8ead).
