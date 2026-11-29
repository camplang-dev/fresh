# Language-server packages — `editor/04-packages/`

- [x] **editor-04-01-watchedFilesScheduleTheirProjects** — A change the client watched on disk makes the server analyze again exactly the projects that read the file (a source, a lock, a package cache entry), never an unrelated file's or another project's, and the server restores and writes nothing.
- [x] **editor-04-02-packageNavigationMatchesProjectReference** — Hover and definition on a name from a library give the same documentation and the same declaration whether the library is a project reference or a restored package.
