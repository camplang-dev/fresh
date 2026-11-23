# camp-lsp-main

The `camp-lsp` executable: the language server of `../camp-lsp/` over the process's standard input and output. It holds no
logic of its own; the protocol, the documents and the queries are in the library. Build it with
`tools/build-debug.sh camp-lsp-main`. Until the last B9.9 slice wires the streams, `main` only returns 0.
