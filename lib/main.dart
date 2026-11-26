import 'package:material_ui/material_ui.dart';

import 'l10n/generated/app_localizations.dart';
import 'l10n/language.dart';

/// App entry. Placeholder until the single app screen is built (FR-APP-01).
void main() => runApp(const BiciRadarApp());

class BiciRadarApp extends StatelessWidget {
  const BiciRadarApp({super.key, this.locale});

  /// Forces a language (tests). Null follows the system (D-015).
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF25C7CE)),
      locale: locale,
      // material_ui's delegates, not the deprecated flutter_localizations
      // ones listed in AppLocalizations.localizationsDelegates.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveAppLocale,
      home: const _Placeholder(),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Text(l.appTitle), Text(l.dataCredits)],
        ),
      ),
    );
  }
}
