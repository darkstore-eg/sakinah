import 'package:material_ui/material_ui.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_update/sakina_update.dart';

/// PHASE 00 / STEP 2 entry point for Android/iOS (apps/mobile).
///
/// This file is the composition root: it wires concrete implementations
/// into domain interfaces and contains no feature logic. The update
/// checker is a placeholder that reports "unknown" — PHASE 00 defines
/// the interface only, with no network or store calls.
void main() {
  runApp(const SakinaApp(updateChecker: _PlaceholderUpdateChecker()));
}

final class _PlaceholderUpdateChecker implements UpdateChecker {
  const _PlaceholderUpdateChecker();

  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

class SakinaApp extends StatelessWidget {
  const SakinaApp({super.key, required this.updateChecker});

  final UpdateChecker updateChecker;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'سَكينة',
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: const Color(0xFF1B5E4B)),
      ),
      home: const _Phase00Shell(),
    );
  }
}

/// Placeholder shell for PHASE 00. No product features and no fake data:
/// real screens arrive with their feature packages in later phases, and
/// visual identity arrives with DESIGN's design_system in STEP 3.
class _Phase00Shell extends StatelessWidget {
  const _Phase00Shell();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            Text('سَكينة', style: TextStyle(fontSize: 32)),
            SizedBox(height: 8),
            Text('PHASE 00 — تأسيس البنية'),
          ],
        ),
      ),
    );
  }
}
