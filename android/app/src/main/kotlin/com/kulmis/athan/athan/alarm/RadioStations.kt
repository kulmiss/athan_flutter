package com.kulmis.athan.athan.alarm

/**
 * Native copy of lib/features/radio/radio_stations.dart, so the home-screen
 * radio widget can play and skip stations without opening the app. Keep the
 * two lists in the same order (test/radio_stations_parity_test.dart checks).
 */
object RadioStations {
    class Station(val id: String, val name: String, val arabic: String, val style: String) {
        /** backup.qurango.net starts fastest; qurango.net is the fallback. */
        val urls: List<String> get() = listOf("https://backup.qurango.net/radio/$id", "https://qurango.net/radio/$id")
    }

    const val FEATURED = "mishary_alafasi"

    val all = listOf(
        Station("mishary_alafasi", "Mishary Alafasy", "مشاري العفاسي", "Hafs · Murattal"),
        Station("abdulrasheed_soufi_assosi", "Abdulrasheed Soufi", "عبدالرشيد صوفي", "Al-Soosi from Abu Amr"),
        Station("abdulrasheed_soufi_khalaf", "Abdulrasheed Soufi", "عبدالرشيد صوفي", "Khalaf from Hamzah"),
        Station("maher", "Maher Al-Muaiqly", "ماهر المعيقلي", "Hafs · Murattal"),
        Station("yasser_aldosari", "Yasser Al-Dosari", "ياسر الدوسري", "Hafs · Murattal"),
        Station("nasser_alqatami", "Nasser Al-Qatami", "ناصر القطامي", "Hafs · Murattal"),
        Station("saud_alshuraim", "Saud Al-Shuraim", "سعود الشريم", "Hafs · Murattal"),
        Station("abdulbasit_abdulsamad", "Abdulbasit Abdulsamad", "عبدالباسط عبدالصمد", "Hafs · Murattal"),
        Station("mohammed_siddiq_alminshawi", "Muhammad Al-Minshawi", "محمد صديق المنشاوي", "Hafs · Murattal"),
        Station("mahmoud_khalil_alhussary", "Mahmoud Al-Husary", "محمود خليل الحصري", "Hafs · Murattal"),
        Station("mix", "Main radio", "الإذاعة الرئيسية", "Many reciters"),
    )

    fun byId(id: String?): Station = all.firstOrNull { it.id == id } ?: all.first()

    /** Next / previous station, wrapping around the list. */
    fun step(id: String?, by: Int): Station {
        val i = all.indexOfFirst { it.id == id }.let { if (it < 0) 0 else it }
        return all[((i + by) % all.size + all.size) % all.size]
    }
}
