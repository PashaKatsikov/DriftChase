import java.io.FileInputStream
import java.util.Properties

// ============================================================
// Drift Chase — Android app module
// ============================================================
// Bundle identity (must stay in sync with the Dart facade):
//   • applicationId + namespace  = com.cctvdrift.cctvdriftchase
//   • MainActivity.kt package    = com.cctvdrift.cctvdriftchase
//   • google-services.json       = com.cctvdrift.cctvdriftchase (when it lands)
//
// Target / min / compile SDKs are chosen to satisfy the TZ and the
// pitfalls documented in `.cursor/rules/gray_part_pitfalls.md`.
// ============================================================

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin MUST be applied after the Android and
    // Kotlin plugins above.
    id("dev.flutter.flutter-gradle-plugin")
}

// The Google Services plugin is only applied once the real
// google-services.json has been dropped in. This lets the project
// build (and the native game boot) before Firebase credentials land.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Optional signing config — pulled from android/key.properties.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystore = keystorePropertiesFile.exists()
if (hasKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.cctvdrift.cctvdriftchase"

    // targetSdk 35 per TZ §6.
    // compileSdk 36 required by flutter_plugin_android_lifecycle and
    // some AppsFlyer transitive deps (see pitfalls §2).
    // minSdk 30 per TZ §6 (Android 11+).
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Core-library desugaring required by flutter_local_notifications
        // 18+ (java.time.*). See pitfalls §5.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.cctvdrift.cctvdriftchase"
        minSdk = 30
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasKeystore) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            signingConfig = if (hasKeystore) {
                signingConfigs.getByName("release")
            } else {
                // Fall back to the debug key so `flutter run --release`
                // still works on machines without the release keystore.
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
