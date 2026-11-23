# Language-server protocol — `editor/02-protocol/`

- [x] **editor-02-01-lifecycle** — `initialize`, `initialized`, `shutdown` and `exit` in order: the initialize answer names the server and the capabilities it has built, a string id is echoed, `shutdown` answers `null`, and the process ends with code 0.
- [x] **editor-02-02-requestStates** — A request before `initialize` is `-32002` and a notification is ignored; a second `initialize`, a request after `shutdown` and an unknown request are errors, and an unknown notification or `$/` notification is ignored.
- [x] **editor-02-03-malformedMessages** — A header block without one valid `Content-Length`, a body that is not JSON, not an object, without a method or with a bad id or method is answered with the protocol's error and the stream stays usable; a message split across reads and several messages in one read are each handled whole.
- [x] **editor-02-04-exitWithoutShutdown** — An `exit` that does not follow `shutdown` ends the process with code 1, and nothing after it is read.
- [x] **editor-02-05-openChangeClose** — An open document is analyzed with the editor's text, not the disk's; a change is published after the 500 ms debounce, three changes inside one window give one publish, a save publishes at once, and closing the document clears its diagnostics.
- [x] **editor-02-06-unicodePositions** — Incremental changes and diagnostic ranges count UTF-16 code units: a surrogate pair is two, so an edit after an emoji lands on the right character and a diagnostic after it is reported at the editor's column.
- [x] **editor-02-07-crlfAndUnlistedFiles** — A document with CRLF line endings is edited by line and column as the editor counts them, and a document no build file lists is answered with an empty diagnostic list.
