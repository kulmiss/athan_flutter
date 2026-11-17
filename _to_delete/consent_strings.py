import json
N = {
'en': {
 'con_title': 'Help improve Salaad',
 'con_body': 'You choose. Nothing is sent unless you turn it on, and you can change this any time in Settings → Privacy & data. The Athan never needs the internet.',
 'privacy_short_body': 'Salaad has no account and no ads, and never sends your name, location or prayer settings. If you allow it, Salaad sends crash reports and usage statistics to Google Firebase to fix bugs and improve the app, and it can receive announcements. Each one is off until you turn it on, and you can change it any time in Settings → Privacy & data. Prayer times, the Athan, widgets and the Qibla work fully offline.',
 'about_private_body': 'Every time is worked out on your phone. There is no account and no ads, and prayer times, the Athan and the Qibla work without internet. Quran Radio uses the internet. Crash reports, usage statistics and announcements are off unless you turn them on in Settings → Privacy & data.',
},
'ar': {
 'con_title': 'ساعد في تحسين Salaad',
 'con_body': 'القرار لك. لا يُرسل أي شيء إلا إذا فعّلته، ويمكنك تغيير ذلك في أي وقت من «الخصوصية والبيانات» في الإعدادات. الأذان لا يحتاج إلى الإنترنت أبدًا.',
 'privacy_short_body': 'لا حساب في Salaad ولا إعلانات، ولا يرسل أبدًا اسمك أو موقعك أو إعدادات صلاتك. إذا سمحت بذلك، يرسل Salaad تقارير الأعطال وإحصاءات الاستخدام إلى Google Firebase لإصلاح الأخطاء وتحسين التطبيق، ويمكنه استقبال الأخبار والتنبيهات. كلٌّ منها متوقف حتى تفعّله، ويمكنك تغييره في أي وقت من «الخصوصية والبيانات» في الإعدادات. أوقات الصلاة والأذان والأدوات والقبلة تعمل دون إنترنت تمامًا.',
 'about_private_body': 'كل الأوقات تُحسب على هاتفك. لا حساب ولا إعلانات، وأوقات الصلاة والأذان والقبلة تعمل دون إنترنت. إذاعة القرآن تستخدم الإنترنت. أما تقارير الأعطال وإحصاءات الاستخدام والأخبار فمتوقفة إلا إذا فعّلتها من «الخصوصية والبيانات» في الإعدادات.',
},
'so': {
 'con_title': 'Naga caawi hagaajinta Salaad',
 'con_body': "Adigaa go'aansanaya. Waxba lama diro ilaa aad shido, waxaadna beddeli kartaa wakhti kasta Dejinta → Asturnaanta iyo xogta. Aadaanku weligiis uma baahna internet.",
 'privacy_short_body': "Salaad ma laha akoon iyo xayeysiis, weligiisna ma diro magacaaga, goobtaada ama dejinta salaaddaada. Haddii aad oggolaato, Salaad wuxuu Google Firebase u diraa warbixinnada cilladaha iyo tirakoobka isticmaalka si cilladaha loo hagaajiyo oo app-ka loo wanaajiyo, wuxuuna heli karaa ogeysiisyo. Mid kasta wuu dansan yahay ilaa aad shido, waxaadna beddeli kartaa wakhti kasta Dejinta → Asturnaanta iyo xogta. Waqtiyada salaadda, aadaanka, widgets-ka iyo qiblada gebi ahaanba internet la'aan ayay shaqeeyaan.",
 'about_private_body': "Waqti kasta taleefankaaga ayaa lagu xisaabiyaa. Ma jiro akoon iyo xayeysiis, waqtiyada salaadda, aadaanka iyo qibladuna internet la'aan ayay shaqeeyaan. Raadiyaha Quraanka ayaa internet isticmaala. Warbixinnada cilladaha, tirakoobka isticmaalka iyo ogeysiisyadu way dansan yihiin ilaa aad ka shido Dejinta → Asturnaanta iyo xogta.",
},
'om': {
 'con_title': 'Salaad fooyyessuuf nu gargaari',
 'con_body': "Murtiin kan kee ti. Hanga ati banattutti homtuu hin ergamu, yeroo barbaadde Qindaa'ina → Dhuunfaa fi daataa keessatti jijjiiruu dandeessa. Azaanni gonkumaa interneetii hin barbaadu.",
 'privacy_short_body': "Salaad herregaa fi beeksisa daldalaa hin qabu, maqaa kee, bakka kee ykn qindaa'ina salaataa kee gonkumaa hin ergu. Yoo ati hayyamte, Salaad dogoggora sirreessuu fi appicha fooyyessuuf gabaasa dogoggoraa fi istaatiksii fayyadamaa gara Google Firebase erga, odeeffannoos fudhachuu danda'a. Tokkoon tokkoon isaanii hanga ati banattutti dhaabbatoo dha, yeroo barbaadde Qindaa'ina → Dhuunfaa fi daataa keessatti jijjiiruu dandeessa. Yeroon salaataa, azaanni, widgets fi qiblaan guutummaatti interneetii malee hojjetu.",
 'about_private_body': "Yeroon hundi bilbila kee irratti herregama. Herregni (account) fi beeksisni daldalaa hin jiru; yeroon salaataa, azaanni fi qiblaan interneetii malee hojjetu. Raadiyoon Qur'aanaa interneetii fayyadama. Gabaasni dogoggoraa, istaatiksiin fayyadamaa fi odeeffannoon hanga ati Qindaa'ina → Dhuunfaa fi daataa keessatti banattutti dhaabbatoo dha.",
},
'am': {
 'con_title': 'Salaadን ለማሻሻል ያግዙ',
 'con_body': 'ምርጫው የእርስዎ ነው። እርስዎ ካላበሩት ምንም አይላክም፣ በማንኛውም ጊዜ በቅንብሮች → ግላዊነት እና መረጃ ውስጥ መቀየር ይችላሉ። አዛኑ ኢንተርኔት ፈጽሞ አያስፈልገውም።',
 'privacy_short_body': 'Salaad መለያ እና ማስታወቂያ የለውም፣ ስምዎን፣ ቦታዎን ወይም የሶላት ቅንብሮችዎን ፈጽሞ አይልክም። ከፈቀዱ፣ ስህተቶችን ለማስተካከል እና መተግበሪያውን ለማሻሻል Salaad የብልሽት ሪፖርቶችን እና የአጠቃቀም ስታቲስቲክስን ወደ Google Firebase ይልካል፣ ዜና እና ማሳሰቢያዎችንም ሊቀበል ይችላል። እያንዳንዳቸው እርስዎ እስኪያበሯቸው ድረስ ጠፍተዋል፣ በማንኛውም ጊዜ በቅንብሮች → ግላዊነት እና መረጃ ውስጥ መቀየር ይችላሉ። የሶላት ሰዓቶች፣ አዛን፣ ዊጀቶች እና ቂብላ ሙሉ በሙሉ ያለ ኢንተርኔት ይሰራሉ።',
 'about_private_body': 'ሁሉም ሰዓቶች በስልክዎ ላይ ይሰላሉ። መለያ እና ማስታወቂያ የለም፣ የሶላት ሰዓቶች፣ አዛን እና ቂብላም ያለ ኢንተርኔት ይሰራሉ። የቁርኣን ሬዲዮ ኢንተርኔት ይጠቀማል። የብልሽት ሪፖርቶች፣ የአጠቃቀም ስታቲስቲክስ እና ዜና በቅንብሮች → ግላዊነት እና መረጃ ውስጥ እስኪያበሯቸው ድረስ ጠፍተዋል።',
},
}
R = {
'en': ("Each one has its own switch in Settings → Privacy & data, and all three are on until you turn them off.",
       "Each one has its own switch in Settings → Privacy & data. All three are off until you turn them on (you are asked once, when you first open the app)."),
'ar': ("لكلٍّ منها مفتاح خاص في «الخصوصية والبيانات» ضمن الإعدادات، وكلها مفعّلة حتى توقفها.",
       "لكلٍّ منها مفتاح خاص في «الخصوصية والبيانات» ضمن الإعدادات، وكلها متوقفة حتى تفعّلها (تُسأل عنها مرة واحدة عند فتح التطبيق أول مرة)."),
'so': ("Mid kasta wuxuu leeyahay fure u gaar ah oo ku jira Dejinta → Asturnaanta iyo xogta, saddexduba way shidan yihiin ilaa aad damiso.",
       "Mid kasta wuxuu leeyahay fure u gaar ah oo ku jira Dejinta → Asturnaanta iyo xogta. Saddexduba way dansan yihiin ilaa aad shido (hal mar ayaa lagu weydiinayaa, marka ugu horreysa ee aad furto app-ka)."),
'om': ("Tokkoon tokkoon isaanii Qindaa'ina → Dhuunfaa fi daataa keessatti furtuu mataa isaa qaba, sadanuu hanga ati dhaamsitutti hojii irra jiru.",
       "Tokkoon tokkoon isaanii Qindaa'ina → Dhuunfaa fi daataa keessatti furtuu mataa isaa qaba. Sadanuu hanga ati banattutti dhaabbatoo dha (yeroo jalqabaa appicha banattu al tokko si gaafatama)."),
'am': ("እያንዳንዳቸው በቅንብሮች → ግላዊነት እና መረጃ ውስጥ የራሳቸው ማብሪያ አላቸው፣ እርስዎ እስኪያጠፏቸው ድረስ ሦስቱም በርተዋል።",
       "እያንዳንዳቸው በቅንብሮች → ግላዊነት እና መረጃ ውስጥ የራሳቸው ማብሪያ አላቸው። እርስዎ እስኪያበሯቸው ድረስ ሦስቱም ጠፍተዋል (መተግበሪያውን ለመጀመሪያ ጊዜ ሲከፍቱ አንድ ጊዜ ይጠየቃሉ)።"),
}
DATE = {'en': 'Last updated: 17 November 2026', 'ar': 'آخر تحديث: 17 نوفمبر 2026', 'so': 'Waxaa la cusbooneysiiyay: 17 Nofembar 2026',
        'om': 'Kan haaromfame: 17 Sadaasa 2026', 'am': 'ለመጨረሻ ጊዜ የተሻሻለው፦ ኖቬምበር 17 2026'}
for l in N:
    p = f'assets/i18n/{l}.json'
    d = json.load(open(p, encoding='utf-8'))
    d.update(N[l])
    a, b = R[l]
    assert a in d['privacy_firebase_body'], (l, 'firebase')
    d['privacy_firebase_body'] = d['privacy_firebase_body'].replace(a, b)
    d['privacy_updated'] = DATE[l]
    at = {k: x for k, x in d.items() if k.startswith('@')}
    rest = {k: d[k] for k in sorted(d) if not k.startswith('@')}
    open(p, 'w', encoding='utf-8').write(json.dumps({**at, **rest}, ensure_ascii=False, indent=1) + '\n')
    print(l, len(rest))
