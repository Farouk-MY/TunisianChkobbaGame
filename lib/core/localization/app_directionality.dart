import 'package:flutter/widgets.dart';

/// Explicit application-level RTL/LTR directionality policy.
///
/// Tunisian Derja (`aeb`) and Arabic (`ar`) always resolve to RTL without
/// relying solely on framework `startsWith('ar')` heuristics, while English
/// (`en`) and French (`fr`) remain LTR.
class AppDirectionalityPolicy {
  AppDirectionalityPolicy._();

  static const Set<String> rtlLanguageCodes = {'aeb', 'ar'};

  static bool isRtl(Locale locale) =>
      rtlLanguageCodes.contains(locale.languageCode.toLowerCase());

  static TextDirection textDirectionFor(Locale locale) =>
      isRtl(locale) ? TextDirection.rtl : TextDirection.ltr;
}

/// Keeps left-to-right technical identifiers (friend codes, emails, ELO badges,
/// card ranks, IDs) ordered naturally even inside an RTL subtree.
class LtrProtectedText extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const LtrProtectedText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(
        data,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      ),
    );
  }
}
