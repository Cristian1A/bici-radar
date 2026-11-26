import 'package:material_ui/material_ui.dart';

/// App entry. Placeholder until the single app screen is built (FR-APP-01).
void main() => runApp(const BiciRadarApp());

class BiciRadarApp extends StatelessWidget {
  const BiciRadarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BiciRadar',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF25C7CE)),
      home: const Scaffold(body: Center(child: Text('BiciRadar'))),
    );
  }
}
