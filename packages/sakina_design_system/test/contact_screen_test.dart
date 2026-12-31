import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

void main() {
  final copied = <String>[];

  setUp(() {
    copied.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final data = call.arguments as Map<Object?, Object?>;
        copied.add(data['text']! as String);
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pump(
    WidgetTester tester, {
    String? subject,
    VoidCallback? onOpenMail,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: SakinaContactScreen(
          title: 'تواصل مع المطور',
          email: 'sakina.app.su@gmail.com',
          subject: subject,
          onOpenMail: onOpenMail,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the address is readable text, not only a mailto link', (
    tester,
  ) async {
    await pump(tester, onOpenMail: () {});
    expect(find.text('sakina.app.su@gmail.com'), findsOneWidget);
    expect(find.textContaining('مجاني وبدون إعلانات'), findsOneWidget);
  });

  testWidgets('copying the address works and says so', (tester) async {
    await pump(tester, onOpenMail: () {});
    await tester.tap(find.byKey(SakinaContactScreen.copyKey));
    await tester.pumpAndSettle();
    expect(copied, ['sakina.app.su@gmail.com']);
    expect(find.text('اتنسخ'), findsOneWidget);
  });

  testWidgets('the mail button is offered when the build can open one', (
    tester,
  ) async {
    var opened = 0;
    await pump(tester, onOpenMail: () => opened++);
    await tester.tap(find.byKey(SakinaContactScreen.mailKey));
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('a build with no mail handling hides the button, not the address',
      (tester) async {
    await pump(tester);
    expect(find.byKey(SakinaContactScreen.mailKey), findsNothing);
    expect(find.text('sakina.app.su@gmail.com'), findsOneWidget);
  });

  testWidgets('the subject is shown so it can be typed by hand', (
    tester,
  ) async {
    await pump(tester, subject: 'مساهمة في سكينة', onOpenMail: () {});
    expect(find.text('مساهمة في سكينة'), findsOneWidget);
  });
}
