import '../../l10n/tr.dart';

/// Hand-picked 24/7 Quran radio stations from MP3Quran.net's free public API
/// (https://www.mp3quran.net/api/v3/radios). Every station is one reciter,
/// pure recitation, 128 kbps MP3.
///
/// Each stream exists on two hosts. backup.qurango.net started fastest in
/// testing (~0.55 s); qurango.net is the fallback when a station returns an
/// error. The native player tries them in that order.
class RadioStation {
  const RadioStation(this.id, this.name, this.arabic, this.style);

  /// MP3Quran radio slug (the last part of the stream URL).
  final String id;
  final String name;
  final String arabic;

  /// Riwayah / recitation style (English data; see [styleLabel]).
  final String style;

  /// Reciter names are proper names; in Arabic the Arabic spelling is used.
  String get displayName => Tr.lang == AppLang.ar ? arabic : (id == 'mix' ? tr('radio_main') : name);

  String get styleLabel => switch (style) {
        'Hafs · Murattal' => tr('radio_style_hafs'),
        'Al-Soosi from Abu Amr' => tr('radio_style_soosi'),
        'Khalaf from Hamzah' => tr('radio_style_khalaf'),
        'Many reciters' => tr('radio_style_many'),
        _ => style,
      };

  /// "مشاري العفاسي · Hafs · Murattal" (Arabic name dropped when it is the title).
  String get subtitle => Tr.lang == AppLang.ar ? styleLabel : '$arabic · $styleLabel';

  List<String> get urls => [
        'https://backup.qurango.net/radio/$id',
        'https://qurango.net/radio/$id',
      ];

  static const featured = 'mishary_alafasi';

  static const all = <RadioStation>[
    RadioStation('mishary_alafasi', 'Mishary Alafasy', 'مشاري العفاسي', 'Hafs · Murattal'),
    RadioStation('abdulrasheed_soufi_assosi', 'Abdulrasheed Soufi', 'عبدالرشيد صوفي', 'Al-Soosi from Abu Amr'),
    RadioStation('abdulrasheed_soufi_khalaf', 'Abdulrasheed Soufi', 'عبدالرشيد صوفي', 'Khalaf from Hamzah'),
    RadioStation('maher', 'Maher Al-Muaiqly', 'ماهر المعيقلي', 'Hafs · Murattal'),
    RadioStation('yasser_aldosari', 'Yasser Al-Dosari', 'ياسر الدوسري', 'Hafs · Murattal'),
    RadioStation('nasser_alqatami', 'Nasser Al-Qatami', 'ناصر القطامي', 'Hafs · Murattal'),
    RadioStation('saud_alshuraim', 'Saud Al-Shuraim', 'سعود الشريم', 'Hafs · Murattal'),
    RadioStation('abdulbasit_abdulsamad', 'Abdulbasit Abdulsamad', 'عبدالباسط عبدالصمد', 'Hafs · Murattal'),
    RadioStation('mohammed_siddiq_alminshawi', 'Muhammad Al-Minshawi', 'محمد صديق المنشاوي', 'Hafs · Murattal'),
    RadioStation('mahmoud_khalil_alhussary', 'Mahmoud Al-Husary', 'محمود خليل الحصري', 'Hafs · Murattal'),
    RadioStation('mix', 'Main radio', 'الإذاعة الرئيسية', 'Many reciters'),
  ];

  static RadioStation byId(String? id) =>
      all.firstWhere((s) => s.id == id, orElse: () => all.first);
}
