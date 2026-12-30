/// SAKINA update checking.
///
/// The app reads one small static JSON manifest over HTTPS and decides
/// whether a newer build exists. Nothing here performs network, store or
/// platform calls: the transport is injected ([ManifestFetcher]) and the
/// package stays pure Dart. No silent install, ever.
library;

export 'src/manifest_update_checker.dart';
export 'src/semantic_version.dart';
export 'src/update_checker.dart';
export 'src/update_info.dart';
export 'src/update_manifest.dart';
export 'src/update_policy.dart';
