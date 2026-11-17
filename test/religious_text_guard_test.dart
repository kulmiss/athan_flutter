import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Rule: religious text (du'as, Athan wording, translations, hadith) must
/// come from the owner, never be written by AI. These guards fail if such
/// text is hard-coded again or the AI-drafted Daily file is shipped.
void main() {
  test('the AI-drafted Daily file is never bundled', () {
    expect(File('assets/data/daily_content.json').existsSync(), isFalse);
  });

  test('Daily Ayah & Dua: only the owner-approved references, built by the fetch script', () {
    // Every card in the bundle comes from tools/verse_lists.md, in the same
    // order, and the file was written by tools/quran/fetch_verses.py (which
    // downloads Tanzil + QuranEnc text verbatim; --verify re-checks it).
    final raw = File('assets/data/daily_verses.json').readAsStringSync();
    final j = jsonDecode(raw) as Map<String, Object?>;
    expect('${j['about']}', contains('tools/quran/fetch_verses.py'));
    final sources = j['sources'] as Map;
    expect('${(sources['arabic'] as Map)['name']}', contains('Tanzil'));
    expect('${(sources['arabic'] as Map)['notice']}', contains('CHANGING IT IS NOT ALLOWED'));
    expect('${(sources['meanings'] as Map)['name']}', 'QuranEnc.com');

    final lists = <String, List<String>>{'ayah': [], 'dua': []};
    String? section;
    for (final line in File('tools/verse_lists.md').readAsLinesSync()) {
      if (line.startsWith('## Ayah')) section = 'ayah';
      if (line.startsWith('## Dua')) section = 'dua';
      final m = RegExp(r'^- (\d+):(\d+)(?:-(\d+))?\s*$').firstMatch(line);
      if (m != null && section != null) lists[section]!.add('${m[1]}:${m[2]}-${m[3] ?? m[2]}');
    }
    for (final kind in ['ayah', 'dua']) {
      final cards = (j[kind] as List).cast<Map>();
      expect([for (final c in cards) '${c['sura']}:${c['from']}-${c['to']}'], lists[kind], reason: kind);
      for (final c in cards) {
        final n = (c['to'] as int) - (c['from'] as int) + 1;
        expect((c['ar'] as List).length, n);
        expect((c['ar'] as List).every((a) => '$a'.trim().isNotEmpty), isTrue);
        for (final lang in ['en', 'so', 'om', 'am']) {
          expect(((c['tr'] as Map)[lang] as List).length, n, reason: '$kind ${c['sura']}:${c['from']} $lang');
        }
      }
    }
    expect(lists['ayah']!.length + lists['dua']!.length, greaterThanOrEqualTo(100));
  });

  test('no Arabic text in code except prayer names and reciter names', () {
    // Allowed: the six prayer names, the reciters' names (radio list) and the
    // name of the Arabic language on the language picker. All interface text
    // lives in assets/i18n, never in code.
    const allowed = {'الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء', 'العربية'};
    final arabic = RegExp(r'[؀-ۿ][؀-ۿً-ٟ\s]*');
    final offenders = <String>[];
    final roots = [Directory('lib'), Directory('android/app/src/main/kotlin')];
    for (final root in roots) {
      if (!root.existsSync()) continue;
      for (final f in root.listSync(recursive: true).whereType<File>()) {
        if (!(f.path.endsWith('.dart') || f.path.endsWith('.kt'))) continue;
        if (f.path.endsWith('radio_stations.dart') || f.path.endsWith('RadioStations.kt')) continue; // reciter names only
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          for (final m in arabic.allMatches(lines[i])) {
            final word = m.group(0)!.trim();
            if (word.isNotEmpty && !allowed.contains(word)) offenders.add('${f.path}:${i + 1}: $word');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
