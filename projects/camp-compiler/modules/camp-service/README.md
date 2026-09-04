# Camp Service

`camp-service` owns the exported compiler-as-a-service façade. Its service,
workspace, and solution-snapshot objects are ordinary owning escaped classes.
Deleting an object releases that ownership; independently returned children
retain the shared backing core and remain usable after their parent façade is
deleted.

`SolutionSnapshot.sourceBytes()` returns a borrowed immutable view. The view is
valid only while that snapshot façade remains alive and open. Callers retain
the snapshot, rather than a raw view, when bytes must outlive the current call.

All configured memory budgets are finite. Zero selects the selected profile's
conservative default. Allocation failure, invalid source, and resource limits
are routine status/diagnostic results in this initial API; B5.2 documents no
checked exceptional failure. Later service integrations may add checked errors
only for exceptional inability to establish or use an external service.
