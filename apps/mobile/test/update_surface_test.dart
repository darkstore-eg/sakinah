import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_mobile/main.dart';
import 'package:sakina_mobile/src/update_notice_store.dart';
import 'package:sakina_mobile/src/url_opener.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';
import 'package:sakina_update/sakina_update.dart';

final downloadUrl = Uri.parse(
  'https://github.com/darkstore-eg/sakinah/releases/download/apk-run-6/app-release.apk',
);

final class _StubChecker implements UpdateChecker {
  _StubChecker(this.info);

  final UpdateInfo info;

  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => Success(info);
}

final class _ThrowingChecker implements UpdateChecker {
  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => throw StateError('offline');
}

UpdateInfo newer({int code = 2, String version = '1.1.0'}) => UpdateInfo(
  availability: UpdateAvailability.updateAvailable,
  latestVersion: version,
  latestVersionCode: code,
  releaseNotes: 'شاشة تحديث + إصلاح المواقيت',
  platformUrls: {UpdatePlatform.android: downloadUrl},
);

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    required UpdateChecker checker,
    UpdateNoticeStore? noticeStore,
    Future<bool> Function(Uri url)? opener,
  }) async {
    // Tall enough that the whole surface builds: a short viewport would
    // leave the download button unbuilt and the test would pass by luck.
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      SakinaApp(
        updateChecker: checker,
        settingsStore: MemorySettingsStore(),
        updateNoticeStore: noticeStore ?? MemoryUpdateNoticeStore(),
        urlOpener: opener,
        versionName: '1.0.0',
        versionCode: 1,
        now: () => DateTime(2026, 12, 30, 12),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a newer build shows the update surface with its notes', (
    tester,
  ) async {
    await pumpApp(tester, checker: _StubChecker(newer()));

    expect(find.text('تحديث متاح'), findsOneWidget);
    expect(find.text('1.1.0'), findsOneWidget);
    expect(find.text('عندك 1.0.0'), findsOneWidget);
    expect(find.text('شاشة تحديث + إصلاح المواقيت'), findsOneWidget);
    expect(find.text('افتح لينك التحميل'), findsOneWidget);
    // The surface says the install is manual and is not a Play update.
    expect(find.textContaining('مش تحديث من متجر Play'), findsOneWidget);
  });

  testWidgets('the same version shows nothing at all', (tester) async {
    await pumpApp(
      tester,
      checker: _StubChecker(
        const UpdateInfo(availability: UpdateAvailability.upToDate),
      ),
    );
    expect(find.text('تحديث متاح'), findsNothing);
    expect(find.text('افتح لينك التحميل'), findsNothing);
  });

  testWidgets('an unknown result shows nothing at all', (tester) async {
    await pumpApp(tester, checker: _StubChecker(const UpdateInfo.unknown()));
    expect(find.text('تحديث متاح'), findsNothing);
  });

  testWidgets('a failing check leaves the app working', (tester) async {
    await pumpApp(tester, checker: _ThrowingChecker());
    expect(find.text('تحديث متاح'), findsNothing);
    expect(find.text('مواقيت اليوم'), findsOneWidget);
  });

  testWidgets('dismissing hides the surface and keeps it away next launch', (
    tester,
  ) async {
    final store = MemoryUpdateNoticeStore();
    await pumpApp(tester, checker: _StubChecker(newer()), noticeStore: store);
    expect(find.text('تحديث متاح'), findsOneWidget);

    await tester.tap(find.text('مش دلوقتي'));
    await tester.pumpAndSettle();
    expect(find.text('تحديث متاح'), findsNothing);
    expect(find.text('مواقيت اليوم'), findsOneWidget);
    expect(await store.dismissedVersionCode(), 2);

    // Next launch, same store: the same version stays quiet.
    await pumpApp(tester, checker: _StubChecker(newer()), noticeStore: store);
    expect(find.text('تحديث متاح'), findsNothing);
  });

  testWidgets('a newer version than the dismissed one shows again', (
    tester,
  ) async {
    final store = MemoryUpdateNoticeStore(2);
    await pumpApp(
      tester,
      checker: _StubChecker(newer(code: 3, version: '1.2.0')),
      noticeStore: store,
    );
    expect(find.text('تحديث متاح'), findsOneWidget);
  });

  testWidgets('the download button opens the https APK link', (tester) async {
    final opened = <Uri>[];
    final store = MemoryUpdateNoticeStore();
    await pumpApp(
      tester,
      checker: _StubChecker(newer()),
      noticeStore: store,
      opener: (url) async {
        opened.add(url);
        return true;
      },
    );

    await tester.tap(find.text('افتح لينك التحميل'));
    await tester.pumpAndSettle();

    expect(opened, [downloadUrl]);
    // Acting on it also counts as an answer: no repeat next launch.
    expect(find.text('تحديث متاح'), findsNothing);
    expect(await store.dismissedVersionCode(), 2);
  });

  testWidgets('a required update says so and is still dismissible', (
    tester,
  ) async {
    await pumpApp(
      tester,
      checker: _StubChecker(
        UpdateInfo(
          availability: UpdateAvailability.updateRequired,
          latestVersion: '2.0.0',
          latestVersionCode: 9,
          platformUrls: {UpdatePlatform.android: downloadUrl},
        ),
      ),
    );
    expect(find.textContaining('بقت قديمة'), findsOneWidget);
    await tester.tap(find.text('مش دلوقتي'));
    await tester.pumpAndSettle();
    expect(find.text('تحديث متاح'), findsNothing);
    expect(find.text('مواقيت اليوم'), findsOneWidget);
  });
}
