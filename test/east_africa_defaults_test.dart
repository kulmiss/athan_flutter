import 'package:salaad/core/prayer/calculation_method.dart';
import 'package:salaad/data/cities.dart';
import 'package:salaad/data/settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Defaults for the app's audience (Somali people and East Africa).
void main() {
  City city(String name) => kCities.firstWhere((c) => c.name == name);

  group('Default method', () {
    const mwl = CalculationMethod.muslimWorldLeague;
    for (final (name, expected) in [
      ('Mogadishu', mwl), ('Hargeisa', mwl), ('Bosaso', mwl), ('Garowe', mwl), ('Kismayo', mwl),
      ('Berbera', mwl), ('Borama', mwl), ('Las Anod', mwl), ('Erigavo', mwl),
      ('Djibouti', mwl), ('Tadjourah', mwl),
      ('Jigjiga', mwl), ('Dire Dawa', mwl), ('Gode', mwl), ('Addis Ababa', mwl),
      ('Nairobi', mwl), ('Eastleigh', mwl), ('Garissa', mwl), ('Wajir', mwl), ('Mandera', mwl), ('Mombasa', mwl),
      ('Kampala', mwl), ('Dar es Salaam', mwl), ('Zanzibar', mwl),
      // Neighbours keep their own conventions.
      ('Aden', CalculationMethod.ummAlQura), ("Sana'a", CalculationMethod.ummAlQura),
      ('Makkah', CalculationMethod.ummAlQura), ('Dubai', CalculationMethod.dubai),
      ('Khartoum', CalculationMethod.egyptian), ('Cairo', CalculationMethod.egyptian),
      // Diaspora.
      ('Minneapolis', CalculationMethod.isna), ('Toronto', CalculationMethod.isna),
      ('London', mwl), ('Oslo', mwl), ('Stockholm', mwl),
    ]) {
      test('$name → ${expected.name}', () {
        final c = city(name);
        expect(CalculationMethod.suggestFor(c.lat, c.lng), expected);
      });
    }
  });

  test("Asr defaults to Shafi'i (standard); Hanafi is opt-in", () {
    expect(const AppSettings().asrHanafi, isFalse);
  });

  group('City search', () {
    List<String> find(String q) => kCities.where((c) => c.matches(q.toLowerCase())).map((c) => c.name).toList();

    test('every city in the brief is in the offline list', () {
      for (final n in [
        'Mogadishu', 'Hargeisa', 'Bosaso', 'Garowe', 'Kismayo', 'Baidoa', 'Beledweyne', 'Galkayo', 'Burao',
        'Berbera', 'Borama', 'Las Anod', 'Djibouti', 'Jigjiga', 'Dire Dawa', 'Gode', 'Addis Ababa', 'Nairobi',
        'Garissa', 'Wajir', 'Mandera', 'Mombasa', 'Eastleigh', 'Kampala', 'Dar es Salaam', 'Zanzibar',
        'Minneapolis', 'Columbus', 'Seattle', 'Toronto', 'London', 'Birmingham', 'Stockholm', 'Oslo',
      ]) {
        expect(kCities.any((c) => c.name == n), isTrue, reason: n);
      }
    });

    test('Somali spellings find the city', () {
      expect(find('muqdisho'), contains('Mogadishu'));
      expect(find('hargeysa'), contains('Hargeisa'));
      expect(find('boosaaso'), contains('Bosaso'));
      expect(find('burco'), contains('Burao'));
      expect(find('laascaanood'), contains('Las Anod'));
      expect(find('gaalkacyo'), contains('Galkayo'));
      expect(find('kismaayo'), contains('Kismayo'));
      expect(find('baydhabo'), contains('Baidoa'));
      expect(find('jijiga'), contains('Jigjiga'));
    });

    test('"somaliland" lists its cities', () {
      expect(find('somaliland'), containsAll(['Hargeisa', 'Berbera', 'Burao', 'Borama']));
    });

    test('no duplicate entries', () {
      final keys = kCities.map((c) => '${c.name}|${c.country}').toList();
      expect(keys.toSet().length, keys.length);
    });

    test('coordinates are valid', () {
      for (final c in kCities) {
        expect(c.lat, inInclusiveRange(-90, 90), reason: c.name);
        expect(c.lng, inInclusiveRange(-180, 180), reason: c.name);
      }
    });
  });
}
