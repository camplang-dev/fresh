# Natural integer widths — `targets/01-natural-width/`

The target-assumption refusal is checked on initial, cached and direct-image starts (hq#923).

- [x] **targets-01-01-naturalWidthRange** — The natural-width range options (`--natural-min`, `--natural-max`) change what a compilation accepts for plain `nint` and `nuint`: a carrier the default range rejects compiles under a wider one, the command line wins over the build file, a width outside 2, 4 and 8 is refused, a program whose host integer lies outside the range is refused when it starts with a message that names the options, and a program that checked a type specifier's width range runs on a host inside it.
