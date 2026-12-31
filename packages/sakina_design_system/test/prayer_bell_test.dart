import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

Widget row({required bool bellOn, VoidCallback? onBellTap}) => MaterialApp(
      theme: sakinaTheme(),
      home: Scaffold(
        body: PrayerRow(
          name: 'الفجر',
          time: '٠٥:١٢',
          bellOn: bellOn,
          onBellTap: onBellTap ?? () {},
        ),
      ),
    );

void main() {
  testWidgets('the bell shows the state it is given', (tester) async {
    await tester.pumpWidget(row(bellOn: true));
    expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);

    await tester.pumpWidget(row(bellOn: false));
    await tester.pump();
    expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
  });

  testWidgets('the bell is a real control on the home screen', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      row(bellOn: true, onBellTap: () => tapped++),
    );
    await tester.tap(find.byIcon(Icons.notifications_active_outlined));
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('a row with no handler shows the state, not a button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: sakinaTheme(),
        home: const Scaffold(
          body: PrayerRow(name: 'الشروق', time: '٠٦:٤٠'),
        ),
      ),
    );
    // Sunrise is not a prayer: no bell to press.
    expect(find.byType(IconButton), findsNothing);
  });
}
