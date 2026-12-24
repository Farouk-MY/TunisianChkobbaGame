import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Controlled Material fallback delegate for Tunisian Arabic (`aeb`).
///
/// Flutter's built-in `GlobalMaterialLocalizations.delegate` rejects `Locale('aeb')`.
/// This delegate supplies Arabic RTL framework strings ("OK", cancel, tooltips,
/// date pickers) so `MaterialApp` runs cleanly while all app-owned strings
/// resolve from `lib/l10n/app_aeb.arb` (`AppLocalizations`).
class AebMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const AebMaterialLocalizationsDelegate();

  static const delegate = AebMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'aeb';

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(const Locale('ar'));

  @override
  bool shouldReload(
          covariant LocalizationsDelegate<MaterialLocalizations> old) =>
      false;
}

/// Controlled Cupertino fallback delegate for Tunisian Arabic (`aeb`).
class AebCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const AebCupertinoLocalizationsDelegate();

  static const delegate = AebCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'aeb';

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate.load(const Locale('ar'));

  @override
  bool shouldReload(
          covariant LocalizationsDelegate<CupertinoLocalizations> old) =>
      false;
}

/// Controlled Widgets RTL delegate for Tunisian Arabic (`aeb`).
class AebWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const AebWidgetsLocalizationsDelegate();

  static const delegate = AebWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'aeb';

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      GlobalWidgetsLocalizations.delegate.load(const Locale('ar'));

  @override
  bool shouldReload(
          covariant LocalizationsDelegate<WidgetsLocalizations> old) =>
      false;
}
