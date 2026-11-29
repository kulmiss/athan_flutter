plugins {
    id("com.android.library") version "8.5.2"
    id("org.jetbrains.kotlin.android") version "1.9.24"
    id("app.cash.paparazzi") version "1.3.5"
}
android {
    namespace = "com.kulmis.salaad"
    compileSdk = 35
    defaultConfig { minSdk = 24 }
    sourceSets["main"].res.srcDirs("../../android/app/src/main/res")
    sourceSets["main"].java.srcDirs("../../android/app/src/main/kotlin/com/kulmis/salaad/widget/v2")
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    kotlinOptions { jvmTarget = "17" }
}
dependencies { testImplementation("junit:junit:4.13.2") }
tasks.withType<Test>().configureEach {
    listOf("shots.locale", "shots.theme", "shots.fontScale").forEach { k ->
        System.getProperty(k)?.let { systemProperty(k, it) }
    }
    maxHeapSize = "1g"
}
