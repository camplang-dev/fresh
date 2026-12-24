# Maintaining the Camp language reference

Read the [editorial appendix](6-01-appendix.md) before editing. It governs writing style, verification and maintenance.

- Edit the numbered Markdown files directly. Preserve [published anchors](6-01-appendix.md#assigning-topic-identifiers) and leave `index.md` in place for `doctool.mjs` to maintain.
- [Verify Camp examples](6-01-appendix.md#code-examples-verification) with the compiler, including examples intended to fail.
- After editing, run the [maintenance commands](6-01-appendix.md#maintaining-indexes-references) from this directory with Node.js 24 or later. Review the resulting changes.

```text
node doctool.mjs update
node doctool.mjs check
```
