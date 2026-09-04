# Borrowed and Buffered WIR Readers

`readWirImage` creates an immutable borrowed view over caller-owned contiguous
bytes. Those bytes may be ordinary memory or an operating-system memory map;
Waystone does not own or release them. Header, section, record, and payload
views remain valid until the caller releases or mutates the backing storage.
Record access returns slices and does not allocate row objects.

`WirBufferedReader` works through `WirReadSource`. It reads a 92-byte header,
one 40-byte directory entry at a time, and a 256-byte checksum window. Section
payloads are copied only into a caller-provided buffer. Validation scans section
pairs without retaining a directory copy, trading CPU for a bounded memory
profile suitable for legacy hosts.

Both profiles reject offset/length overflow before forming pointers. An
explicit maximum addressable extent enforces 32-bit addressability independently
of the host. An image outside that extent returns `RESOURCE_LIMIT`; values are
never truncated to the host pointer width.
