import 'package:salaad/data/athan_catalog.dart';
import 'package:salaad/data/settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Default Athan: Nasser Al-Qatami (short), with fade-in at 80% volume.
void main() {
  const qatami = AthanSound(
      id: AthanSound.defaultId, title: 'Nasser Al-Qatami', region: 'Default · Saudi Arabia',
      fajr: false, short: true, duration: Duration(milliseconds: 13200));
  const other = AthanSound(
      id: 'athan_short_ali_mullah', title: 'Ali Mullah', region: 'Saudi Arabia',
      fajr: false, short: true, duration: Duration(seconds: 15));
  const full = AthanSound(
      id: 'athan_makkah', title: 'Makkah', region: 'Saudi Arabia', fajr: false, duration: Duration(minutes: 3));
  const cat = AthanCatalog([other, full, qatami]);

  test('every prayer defaults to the short Nasser Al-Qatami', () {
    expect(const AppSettings().sounds, everyElement(AthanSound.defaultId));
    expect(AthanSound.defaultId, 'athan_short_nasser_al_qatami');
  });

  test('a saved "default" plays Nasser Al-Qatami (short)', () {
    expect(cat.byId('default').id, AthanSound.defaultId);
    expect(cat.byId('athan_missing_file').id, AthanSound.defaultId);
    expect(cat.byId('athan_makkah').id, 'athan_makkah');
  });

  test('it is at the top of the Short list', () {
    expect(cat.shorts.first.id, AthanSound.defaultId);
  });

  test('fade-in is on and volume is 80% by default', () {
    const s = AppSettings();
    expect(s.athanFadeIn, isTrue);
    expect(s.athanVolume, 0.8);
    final empty = AppSettings.fromJson(const {});
    expect(empty.athanFadeIn, isTrue);
    expect(empty.athanVolume, 0.8);
  });
}
