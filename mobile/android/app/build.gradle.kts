import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The release key (cnv-firma.jks) and its passwords are in android/key.properties, which stays
// on the PC and out of git (see key.properties.example). Without it a release stops: signed with
// the debug key it would not install over the published app, and the Play Store refuses it.
val releaseKey = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasReleaseKey = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !releaseKey.getProperty(it).isNullOrBlank() }

android {
    namespace = "it.stardustxyz.cnv"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        applicationId = "it.stardustxyz.cnv"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(releaseKey.getProperty("storeFile"))
                storePassword = releaseKey.getProperty("storePassword")
                keyAlias = releaseKey.getProperty("keyAlias")
                keyPassword = releaseKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKey) signingConfig = signingConfigs.getByName("release")
        }
    }
}

// Google Play forbids an app that updates itself from elsewhere: the bundle for the store needs
// --dart-define=CNV_STORE=true, which turns off the updates from GitHub (lib/data/updates.dart).
// Flutter passes each define in base64, with commas between them.
val forStore = (findProperty("dart-defines") as String?).orEmpty().split(",").filter { it.isNotEmpty() }
    .any { String(Base64.getDecoder().decode(it)) == "CNV_STORE=true" }

gradle.taskGraph.whenReady {
    if (!forStore && allTasks.any { it.project == project && it.name == "bundleRelease" }) {
        throw GradleException("Per il Play Store serve: flutter build appbundle --release --dart-define=CNV_STORE=true")
    }
    val release = allTasks.any { it.project == project && it.name in listOf("packageRelease", "bundleRelease") }
    if (release && !hasReleaseKey) {
        throw GradleException("Manca la chiave di firma: completa android/key.properties (vedi key.properties.example).")
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}

flutter {
    source = "../.."
}
