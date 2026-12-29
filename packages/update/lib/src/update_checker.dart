import 'package:sakina_core/core.dart';

import 'update_info.dart';

/// Checks whether a newer SAKINA build exists.
///
/// Implementations must never install anything silently and must return
/// [UpdateAvailability.unknown] (inside a [Success]) rather than failing
/// when the check simply cannot be performed, e.g. while offline.
abstract interface class UpdateChecker {
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  });
}

/// Opens the official update destination for [platform]
/// (store listing or web reload flow). Returns false when no
/// destination could be opened.
abstract interface class UpdateLauncher {
  Future<Result<bool>> openUpdatePage({
    required UpdatePlatform platform,
    required UpdateInfo info,
  });
}
