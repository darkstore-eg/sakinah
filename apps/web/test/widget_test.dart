import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_update/sakina_update.dart';

import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_web/main.dart';

final class _FakeUpdateChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

void main() {
  testWidgets('home shows controller-computed Cairo times, not sample data', (
    tester,
  ) async {
    await tester.pumpWidget(
      SakinaApp(
        updateChecker: _FakeUpdateChecker(),
        now: () => DateTime(2026, 12, 30, 12),
      ),
    );
    expect(find.text(kAppNameAr), findsOneWidget);
    expect(find.text('مواقيت اليوم'), findsOneWidget);
    // Cairo 2026-12-30, Egyptian method: Fajr 05:18, Asr 14:46 (next
    // prayer at noon) — the verified prayer_logic reference table.
    expect(find.text('05:18'), findsOneWidget);
    expect(find.text('14:46'), findsWidgets);
    expect(find.text('العصر'), findsWidgets);
  });
}
