import 'package:bici_radar/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app starts and shows its name', (tester) async {
    await tester.pumpWidget(const BiciRadarApp());
    await tester.pumpAndSettle();
    expect(find.text('BiciRadar'), findsOneWidget);
  });

  testWidgets('AC-16.1 Spanish system language shows Spanish text', (
    tester,
  ) async {
    await tester.pumpWidget(const BiciRadarApp(locale: Locale('es', 'ES')));
    await tester.pumpAndSettle();
    expect(
      find.text('Datos: EMT Madrid (BiciMAD) · CC BY-NC 2.0 · modificados'),
      findsOneWidget,
    );
  });

  testWidgets('AC-16.2 other languages show English text', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(const BiciRadarApp());
    await tester.pumpAndSettle();
    expect(
      find.text('Data: EMT Madrid (BiciMAD) · CC BY-NC 2.0 · modified'),
      findsOneWidget,
    );
  });
}
