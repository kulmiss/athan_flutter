import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/core/website.dart';
import 'package:salaad/l10n/tr.dart';

/// The in-app privacy policy must show every privacy section that exists in
/// the language files (a section that is translated but never shown is a
/// policy that doesn't match what the app does).
void main() {
  test('every privacy_* section in the language files is shown in the app', () {
    final en = jsonDecode(File('assets/i18n/en.json').readAsStringSync()) as Map<String, dynamic>;
    final sections = en.keys
        .where((k) => k.startsWith('privacy_') && k.endsWith('_body'))
        .map((k) => k.substring(0, k.length - '_body'.length))
        .toList();
    final screen = File('lib/features/settings/settings_screen.dart').readAsStringSync();
    final start = screen.indexOf('class _PrivacyText');
    final end = screen.indexOf('\nclass ', start + 10);
    final policy = screen.substring(start, end);
    for (final s in sections) {
      expect(policy, contains("tr('$s')"), reason: '$s title is not shown');
      expect(policy, contains("tr('${s}_body')"), reason: '$s body is not shown');
    }
    expect(sections, contains('privacy_firebase'));
  });

  test('the policy says what the app does: Firebase on by default, can be turned off', () {
    final en = jsonDecode(File('assets/i18n/en.json').readAsStringSync()) as Map<String, dynamic>;
    final body = en['privacy_firebase_body'] as String;
    expect(body, contains('on when you install the app'));
    expect(body, contains('turn any of them off'));
    expect(body, contains('advertising ID is not collected'));
    expect(en['privacy_short_body'], isNot(contains('no analytics')));
  });

  test('every terms_* section in the language files is shown in the app', () {
    final en = jsonDecode(File('assets/i18n/en.json').readAsStringSync()) as Map<String, dynamic>;
    final sections = en.keys
        .where((k) => k.startsWith('terms_') && k.endsWith('_body'))
        .map((k) => k.substring(0, k.length - '_body'.length))
        .toList();
    final screen = File('lib/features/settings/settings_screen.dart').readAsStringSync();
    final start = screen.indexOf('class _TermsText');
    final end = screen.indexOf('\nclass ', start + 10);
    final terms = screen.substring(start, end);
    for (final s in sections) {
      expect(terms, contains("tr('$s')"), reason: '$s title is not shown');
      expect(terms, contains("tr('${s}_body')"), reason: '$s body is not shown');
    }
    expect(sections, containsAll(['terms_free', 'terms_licences', 'terms_contact']));
  });

  test('the policy covers deletion, children, rights (Ethiopia 1321/2024, GDPR) and a contact', () {
    for (final l in ['en', 'ar', 'so', 'om', 'am']) {
      final m = jsonDecode(File('assets/i18n/$l.json').readAsStringSync()) as Map<String, dynamic>;
      for (final k in ['privacy_delete', 'privacy_children', 'privacy_rights', 'privacy_contact']) {
        expect((m['${k}_body'] as String?)?.trim(), isNotEmpty, reason: '$l $k');
        expect(m['${k}_body'], contains('info@kulmiss.com'), reason: '$l $k');
      }
      expect(m['privacy_rights_body'], contains('1321/2024'), reason: l);
      expect(m['privacy_rights_body'], contains('GDPR'), reason: l);
      expect(m['terms_updated'], m['privacy_updated'], reason: '$l: both updated on the same day');
    }
  });

  test('privacy and terms link to the website pages in the app language', () {
    expect(Website.base, 'https://salaad.kulmiss.com');
    expect(Website.page('privacy', AppLang.so), 'https://salaad.kulmiss.com/so/privacy/');
    expect(Website.page('terms', AppLang.ar), 'https://salaad.kulmiss.com/ar/terms/');
    final screen = File('lib/features/settings/settings_screen.dart').readAsStringSync();
    expect(screen, contains("_OnlineLink('privacy')"));
    expect(screen, contains("_OnlineLink('terms')"));
  });
}
