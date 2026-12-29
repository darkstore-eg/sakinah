import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_update/sakina_update.dart';

import 'package:sakina_mobile/main.dart';

final class _FakeUpdateChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

void main() {
  testWidgets('PHASE 00 shell shows the app name', (tester) async {
    await tester.pumpWidget(SakinaApp(updateChecker: _FakeUpdateChecker()));
    expect(find.text('سَكينة'), findsOneWidget);
    expect(find.text('PHASE 00 — تأسيس البنية'), findsOneWidget);
  });
}
