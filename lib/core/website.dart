import '../l10n/tr.dart';

/// The Salaad website (built from the separate salaad-site project).
/// The privacy policy and terms there are the same texts as in the app.
class Website {
  const Website._();

  static const base = 'https://salaad.kulmiss.com';

  /// A page in [lang] (the app's current language by default):
  /// `https://salaad.kulmiss.com/so/privacy/`.
  static String page(String name, [AppLang? lang]) => '$base/${(lang ?? Tr.lang).code}/$name/';
}
