import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase (crash reports, usage statistics, announcements). Put the file from
// the Firebase console at android/app/google-services.json. Without it the app
// still builds and runs; Firebase simply stays off.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    // Uploads the R8 mapping file so Kotlin crash stack traces are readable.
    apply(plugin = "com.google.firebase.crashlytics")
} else {
    logger.warn("Salaad: android/app/google-services.json not found, building without Firebase.")
}

// Release signing: create android/key.properties (never commit it) with
//   storePassword=…  keyPassword=…  keyAlias=upload  storeFile=C:/path/to/upload-keystore.jks
// Without it, release builds fall back to the debug key so `flutter run --release` works,
// but such a build can't be uploaded to Google Play.
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val hasReleaseKey = keyProps.getProperty("storeFile") != null

android {
    namespace = "com.kulmis.salaad"
    // Google Play: new apps and updates must target Android 16 (API 36) from 31 Aug 2026.
    compileSdk = maxOf(36, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // The app picks its own language (Settings → Language) and native text
    // (notifications, widgets) comes from res/values-<lang>. Play would split the
    // bundle by language and install only the phone's languages, so a phone in
    // English with the app in Somali got English notifications and widgets.
    // Keep every language in the base APK (a few KB).
    bundle {
        language {
            enableSplit = false
        }
    }

    defaultConfig {
        // Play Store ID (permanent once uploaded). Same as the namespace and the
        // Kotlin package (com.kulmis.salaad).
        applicationId = "com.kulmis.salaad"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Android 7.0+: covers ~98% of active devices and gives us Chronometer
        // countdowns in widgets and modern notification APIs.
        minSdk = maxOf(24, flutter.minSdkVersion)
        targetSdk = maxOf(36, flutter.targetSdkVersion)
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
            // Smaller APK = faster install, less RAM and faster cold start on low-end phones.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // JVM unit tests: native prayer engine vs the reference fixture.
    testImplementation("junit:junit:4.13.2")
}
