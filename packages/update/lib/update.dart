/// SAKINA update interfaces (PHASE 00 — interfaces only).
///
/// Nothing in this package performs network, store, or platform calls.
/// Implementations arrive in a later phase behind these contracts:
/// a static JSON manifest first, then platform store update flows.
library;

export 'src/semantic_version.dart';
export 'src/update_checker.dart';
export 'src/update_info.dart';
export 'src/update_policy.dart';
