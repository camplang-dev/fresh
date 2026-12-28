# Aliases selected by a target fact — `targets/02-aliases/`

The existing **targets-02-01-targetSelectedAliasChecks** also checks selected string encodings through ordinary struct stores and initializers, including both widths and physical terminators (hq#918).

The same scenario rejects a function alias used as a value without a shared static callable type, including differences in parameter types, lifetime contracts and calling conventions (hq#919).
It also checks settled calling conventions at casts and implicit conversions, including target/flag specifier aliases and the raw fn* fence (hq#1030). Matching target-deferred alias casts are Fresh-only for Bootstrap BUG-749 (hq#1032); both configured-flag branches agree with Bootstrap.

- [x] **targets-02-01-targetSelectedAliasChecks** — An alias that a target fact selects is a second name for its arms: a check that needs the type's pointer-bearing shape accepts the alias when every arm has it (an `escaped` field of the alias, plain or optional) and rejects it when an arm lacks it, as the bootstrap does (tix 6867); a callable newtype ascription accepts a parameter written with the same alias, and rejects other arms, a plain type against an alias, an alias against a plain type and another alias with the same arms (tix 6cb7, tix c833). hq#104: a local specifier is accepted under a proving `configured` guard and refused in the else branch or under a weaker disjunction.
