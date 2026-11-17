import json
N = {
'en': {
 'con_body': 'These are on to help us fix problems and make Salaad better. Nothing personal is sent, and they only use the internet when it is available. You can turn any of them off here, or any time in Settings → Privacy & data. The Athan never needs the internet.',
 'privacy_short_body': 'Salaad has no account and no ads, and never sends your name, location or prayer settings. To fix bugs and improve the app, Salaad sends crash reports and usage statistics to Google Firebase, and it can receive announcements. All three are on when you install the app, and you can turn each one off at any time in Settings → Privacy & data. Prayer times, the Athan, widgets and the Qibla work fully offline.',
 'about_private_body': 'Every time is worked out on your phone. There is no account and no ads, and prayer times, the Athan and the Qibla work without internet. Quran Radio uses the internet. Crash reports, usage statistics and announcements use it too, when it is available; you can turn them off in Settings → Privacy & data.',
},
'ar': {
 'con_body': 'هذه مفعّلة لتساعدنا على إصلاح المشكلات وتحسين Salaad. لا يُرسل أي شيء شخصي، ولا تستخدم الإنترنت إلا عند توفره. يمكنك إيقاف أيٍّ منها هنا، أو في أي وقت من «الخصوصية والبيانات» في الإعدادات. الأذان لا يحتاج إلى الإنترنت أبدًا.',
 'privacy_short_body': 'لا حساب في Salaad ولا إعلانات، ولا يرسل أبدًا اسمك أو موقعك أو إعدادات صلاتك. لإصلاح الأخطاء وتحسين التطبيق يرسل Salaad تقارير الأعطال وإحصاءات الاستخدام إلى Google Firebase، ويمكنه استقبال الأخبار والتنبيهات. الثلاثة مفعّلة عند تثبيت التطبيق، ويمكنك إيقاف كلٍّ منها في أي وقت من «الخصوصية والبيانات» في الإعدادات. أوقات الصلاة والأذان والأدوات والقبلة تعمل دون إنترنت تمامًا.',
 'about_private_body': 'كل الأوقات تُحسب على هاتفك. لا حساب ولا إعلانات، وأوقات الصلاة والأذان والقبلة تعمل دون إنترنت. إذاعة القرآن تستخدم الإنترنت. وتستخدمه أيضًا تقارير الأعطال وإحصاءات الاستخدام والأخبار عند توفره، ويمكنك إيقافها من «الخصوصية والبيانات» في الإعدادات.',
},
'so': {
 'con_body': "Kuwani way shidan yihiin si ay nooga caawiyaan hagaajinta cilladaha iyo wanaajinta Salaad. Wax shakhsi ah lama diro, internetkana waxay isticmaalaan oo kaliya marka uu jiro. Mid kasta halkan waad ka dami kartaa, ama wakhti kasta Dejinta → Asturnaanta iyo xogta. Aadaanku weligiis uma baahna internet.",
 'privacy_short_body': "Salaad ma laha akoon iyo xayeysiis, weligiisna ma diro magacaaga, goobtaada ama dejinta salaaddaada. Si cilladaha loo hagaajiyo oo app-ka loo wanaajiyo, Salaad wuxuu Google Firebase u diraa warbixinnada cilladaha iyo tirakoobka isticmaalka, wuxuuna heli karaa ogeysiisyo. Saddexduba way shidan yihiin marka aad rakibto app-ka, mid kastana waad dami kartaa wakhti kasta Dejinta → Asturnaanta iyo xogta. Waqtiyada salaadda, aadaanka, widgets-ka iyo qiblada gebi ahaanba internet la'aan ayay shaqeeyaan.",
 'about_private_body': "Waqti kasta taleefankaaga ayaa lagu xisaabiyaa. Ma jiro akoon iyo xayeysiis, waqtiyada salaadda, aadaanka iyo qibladuna internet la'aan ayay shaqeeyaan. Raadiyaha Quraanka ayaa internet isticmaala. Warbixinnada cilladaha, tirakoobka isticmaalka iyo ogeysiisyaduna way isticmaalaan marka uu jiro; waad ka dami kartaa Dejinta → Asturnaanta iyo xogta.",
},
'om': {
 'con_body': "Kunniin dogoggora sirreessuu fi Salaad fooyyessuuf akka nu gargaaraniif banaa dha. Wanti dhuunfaa tokkollee hin ergamu, interneetiis yeroo jiru qofa fayyadamu. Tokkoon tokkoon isaanii as, ykn yeroo barbaadde Qindaa'ina → Dhuunfaa fi daataa keessatti dhaamsuu dandeessa. Azaanni gonkumaa interneetii hin barbaadu.",
 'privacy_short_body': "Salaad herregaa fi beeksisa daldalaa hin qabu, maqaa kee, bakka kee ykn qindaa'ina salaataa kee gonkumaa hin ergu. Dogoggora sirreessuu fi appicha fooyyessuuf, Salaad gabaasa dogoggoraa fi istaatiksii fayyadamaa gara Google Firebase erga, odeeffannoos fudhachuu danda'a. Sadanuu yeroo appicha feetu banaa dha, tokkoon tokkoon isaanii yeroo barbaadde Qindaa'ina → Dhuunfaa fi daataa keessatti dhaamsuu dandeessa. Yeroon salaataa, azaanni, widgets fi qiblaan guutummaatti interneetii malee hojjetu.",
 'about_private_body': "Yeroon hundi bilbila kee irratti herregama. Herregni (account) fi beeksisni daldalaa hin jiru; yeroon salaataa, azaanni fi qiblaan interneetii malee hojjetu. Raadiyoon Qur'aanaa interneetii fayyadama. Gabaasni dogoggoraa, istaatiksiin fayyadamaa fi odeeffannoonis yeroo jiru ni fayyadamu; Qindaa'ina → Dhuunfaa fi daataa keessatti dhaamsuu dandeessa.",
},
'am': {
 'con_body': 'እነዚህ ችግሮችን እንድናስተካክል እና Salaadን እንድናሻሽል እንዲያግዙን በርተዋል። ምንም የግል መረጃ አይላክም፣ ኢንተርኔትም የሚጠቀሙት ሲገኝ ብቻ ነው። ማንኛውንም እዚህ ወይም በማንኛውም ጊዜ በቅንብሮች → ግላዊነት እና መረጃ ውስጥ ማጥፋት ይችላሉ። አዛኑ ኢንተርኔት ፈጽሞ አያስፈልገውም።',
 'privacy_short_body': 'Salaad መለያ እና ማስታወቂያ የለውም፣ ስምዎን፣ ቦታዎን ወይም የሶላት ቅንብሮችዎን ፈጽሞ አይልክም። ስህተቶችን ለማስተካከል እና መተግበሪያውን ለማሻሻል Salaad የብልሽት ሪፖርቶችን እና የአጠቃቀም ስታቲስቲክስን ወደ Google Firebase ይልካል፣ ዜና እና ማሳሰቢያዎችንም ሊቀበል ይችላል። ሦስቱም መተግበሪያውን ሲጭኑ በርተዋል፣ እያንዳንዳቸውን በማንኛውም ጊዜ በቅንብሮች → ግላዊነት እና መረጃ ውስጥ ማጥፋት ይችላሉ። የሶላት ሰዓቶች፣ አዛን፣ ዊጀቶች እና ቂብላ ሙሉ በሙሉ ያለ ኢንተርኔት ይሰራሉ።',
 'about_private_body': 'ሁሉም ሰዓቶች በስልክዎ ላይ ይሰላሉ። መለያ እና ማስታወቂያ የለም፣ የሶላት ሰዓቶች፣ አዛን እና ቂብላም ያለ ኢንተርኔት ይሰራሉ። የቁርኣን ሬዲዮ ኢንተርኔት ይጠቀማል። የብልሽት ሪፖርቶች፣ የአጠቃቀም ስታቲስቲክስ እና ዜናም ኢንተርኔት ሲገኝ ይጠቀማሉ፤ በቅንብሮች → ግላዊነት እና መረጃ ውስጥ ማጥፋት ይችላሉ።',
},
}
# privacy_firebase_body: "off until you turn them on" -> "on when you install, turn off any time"
R = {
'en': ("Each one has its own switch in Settings → Privacy & data. All three are off until you turn them on (you are asked once, when you first open the app).",
       "Each one has its own switch in Settings → Privacy & data. All three are on when you install the app, and you can turn any of them off at any time (they are also shown once, when you first open the app). They only use the internet when it is available; until then, reports and statistics wait on your phone."),
'ar': ("لكلٍّ منها مفتاح خاص في «الخصوصية والبيانات» ضمن الإعدادات، وكلها متوقفة حتى تفعّلها (تُسأل عنها مرة واحدة عند فتح التطبيق أول مرة).",
       "لكلٍّ منها مفتاح خاص في «الخصوصية والبيانات» ضمن الإعدادات. الثلاثة مفعّلة عند تثبيت التطبيق، ويمكنك إيقاف أيٍّ منها في أي وقت (وتُعرض عليك مرة واحدة عند فتح التطبيق أول مرة). لا تستخدم الإنترنت إلا عند توفره، وحتى ذلك الحين تنتظر التقارير والإحصاءات على هاتفك."),
'so': ("Mid kasta wuxuu leeyahay fure u gaar ah oo ku jira Dejinta → Asturnaanta iyo xogta. Saddexduba way dansan yihiin ilaa aad shido (hal mar ayaa lagu weydiinayaa, marka ugu horreysa ee aad furto app-ka).",
       "Mid kasta wuxuu leeyahay fure u gaar ah oo ku jira Dejinta → Asturnaanta iyo xogta. Saddexduba way shidan yihiin marka aad rakibto app-ka, mid kastana waad dami kartaa wakhti kasta (hal mar ayaa laguu muujinayaa, marka ugu horreysa ee aad furto app-ka). Internetka waxay isticmaalaan oo kaliya marka uu jiro; ilaa markaas warbixinnada iyo tirakoobku taleefankaaga ayay ku sugaan."),
'om': ("Tokkoon tokkoon isaanii Qindaa'ina → Dhuunfaa fi daataa keessatti furtuu mataa isaa qaba. Sadanuu hanga ati banattutti dhaabbatoo dha (yeroo jalqabaa appicha banattu al tokko si gaafatama).",
       "Tokkoon tokkoon isaanii Qindaa'ina → Dhuunfaa fi daataa keessatti furtuu mataa isaa qaba. Sadanuu yeroo appicha feetu banaa dha, tokkoon tokkoon isaanii yeroo barbaadde dhaamsuu dandeessa (yeroo jalqabaa appicha banattu al tokko siif agarsiifama). Interneetii yeroo jiru qofa fayyadamu; hanga sanaatti gabaasni fi istaatiksiin bilbila kee irratti eeggatu."),
'am': ("እያንዳንዳቸው በቅንብሮች → ግላዊነት እና መረጃ ውስጥ የራሳቸው ማብሪያ አላቸው። እርስዎ እስኪያበሯቸው ድረስ ሦስቱም ጠፍተዋል (መተግበሪያውን ለመጀመሪያ ጊዜ ሲከፍቱ አንድ ጊዜ ይጠየቃሉ)።",
       "እያንዳንዳቸው በቅንብሮች → ግላዊነት እና መረጃ ውስጥ የራሳቸው ማብሪያ አላቸው። ሦስቱም መተግበሪያውን ሲጭኑ በርተዋል፣ ማንኛውንም በማንኛውም ጊዜ ማጥፋት ይችላሉ (መተግበሪያውን ለመጀመሪያ ጊዜ ሲከፍቱም አንድ ጊዜ ይታያሉ)። ኢንተርኔት የሚጠቀሙት ሲገኝ ብቻ ነው፤ እስከዚያ ሪፖርቶች እና ስታቲስቲክስ በስልክዎ ላይ ይጠብቃሉ።"),
}
for l in N:
    p = f'assets/i18n/{l}.json'
    d = json.load(open(p, encoding='utf-8'))
    d.update(N[l])
    a, b = R[l]
    assert a in d['privacy_firebase_body'], (l, 'firebase')
    d['privacy_firebase_body'] = d['privacy_firebase_body'].replace(a, b)
    at = {k: x for k, x in d.items() if k.startswith('@')}
    rest = {k: d[k] for k in sorted(d) if not k.startswith('@')}
    open(p, 'w', encoding='utf-8').write(json.dumps({**at, **rest}, ensure_ascii=False, indent=1) + '\n')
    print(l, len(rest))
