import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../l10n/generated/app_localizations.dart';
import 'aeb_material_localizations.dart';

/// Centralized localization delegates, supported locales, and safe context lookup.
class AppLocalizationConfig {
  AppLocalizationConfig._();

  static const Locale defaultLocale = Locale('fr');

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
    Locale('aeb'),
  ];

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    AppLocalizations.delegate,
    AebMaterialLocalizationsDelegate.delegate,
    AebCupertinoLocalizationsDelegate.delegate,
    AebWidgetsLocalizationsDelegate.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  static bool isSupportedCode(String? code) =>
      code == 'en' || code == 'fr' || code == 'aeb';

  static Locale resolveLocaleFromCode(String? code) {
    if (isSupportedCode(code)) {
      return Locale(code!);
    }
    return defaultLocale;
  }

  /// Safe localization lookup returning [defaultLocale] translations if an
  /// isolated widget test pumps a screen without [localizationsDelegates].
  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        lookupAppLocalizations(defaultLocale);
  }
}

extension AppLocalizationContext on BuildContext {
  AppLocalizations get l10n => AppLocalizationConfig.of(this);
}
