# History-Preserving Import Procedure

## Decision

The beta repository imports Waystone and each sponsored Ext project through a
deterministic, path-rewriting history transformation. The transformation keeps
the source author, author date, committer date, commit message, parent
relationships, and file history while moving each product beneath its beta
project path. The rewritten commit IDs necessarily differ from the source IDs;
`commit-map.tsv` is the durable correspondence record.

`git filter-repo` was evaluated but is not available in the approved bootstrap
environment. `git subtree add` preserves an ancestry edge but does not preserve
useful path-local blame after adding the project prefix. The selected
`git filter-branch` rehearsal retains path-local blame in the rewritten tree and
has a deterministic source-to-rewritten commit map. It is used only in ignored,
disposable clones and never rewrites an authoritative source repository.

## Source identities and path map

| Logical source | Approved source revision | Beta destination |
|---|---|---|
| Waystone | `d9297f02df4b0d22994cb88a212ab4495b804687` | `projects/wstn-waystone/` |
| sponsored packages repository | `987187fbf9716a3d949d1c3bb4c4a337787b5f2c` | split into the three destinations below |
| `ext-ansiterm` | package revision above | `projects/ext-ansiterm/` |
| `ext-argparser` | package revision above | `projects/ext-argparser/` |
| `ext-json` | package revision above | `projects/ext-json/` |

No source tags existed at either approved revision. The tag policy is therefore
to import no tags and record the absence in `history-import-exceptions.tsv`.
If a later import source has tags, recreate each selected tag as
`import/<product>/<source-tag>` pointing at its mapped rewritten commit; never
silently replace a beta release tag.

## Rehearsal commands

Run this only with source worktrees or clones that are safe to read and a new,
ignored output directory:

```sh
./tools/rehearse-history-import.sh \
  /logical/source/waystone \
  /logical/source/packages \
  tmp/history-rehearsal-a
./tools/write-history-commit-map.sh \
  tmp/history-rehearsal-a \
  docs/migration/commit-map.tsv
```

Repeat with a second empty output location and compare the two generated maps:

```sh
./tools/rehearse-history-import.sh \
  /logical/source/waystone \
  /logical/source/packages \
  tmp/history-rehearsal-b
./tools/write-history-commit-map.sh \
  tmp/history-rehearsal-b \
  tmp/history-rehearsal-b/commit-map.tsv
cmp docs/migration/commit-map.tsv tmp/history-rehearsal-b/commit-map.tsv
```

For the approved actual import, fetch the transformed `master` ref from each
rehearsal clone into beta under a temporary local ref, merge it with
`--allow-unrelated-histories`, verify the tree, then delete the temporary ref
and remote. Do not leave a local-path remote in beta configuration.

## Verification and recovery

Before accepting an import, compare the transformed source tree with its beta
destination using `git diff --no-index`, verify the source/rewrite correspondence
in `commit-map.tsv`, inspect one representative `git blame` result for each
listed product, and ensure `git log --follow` reaches the rewritten history.

If verification fails, abandon the beta import branch or restore beta to the
pre-import commit using the recorded pre-import commit ID; do not reset, clean,
or mutate either source repository. Re-run the rehearsal into a new ignored
directory, update the exception record only with an explicit approval, and
repeat verification.
