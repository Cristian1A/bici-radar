import 'package:bici_radar/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app starts and shows its name', (tester) async {
    await tester.pumpWidget(const BiciRadarApp());
    expect(find.text('BiciRadar'), findsOneWidget);
  });
}
