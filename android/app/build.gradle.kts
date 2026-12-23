import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasKeystoreProperties = keystorePropertiesFile.exists()
if (hasKeystoreProperties) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

// Fail fast on release builds when android/key.properties is absent instead of
// falling back to debug signing (FR-REL-02). Manifest inspection tasks (e.g.
// processReleaseMainManifest) remain runnable without the upload keystore.
val requestingSignedRelease = gradle.startParameter.taskNames.any { name ->
    name.contains("Release", ignoreCase = true) &&
        !name.contains("Manifest", ignoreCase = true)
}
if (requestingSignedRelease && !hasKeystoreProperties) {
    throw GradleException("android/key.properties is missing — see docs/release.md")
}

android {
    namespace = "com.snapcallabs.snapcal"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.snapcallabs.snapcal"
        // Pinned so a Flutter upgrade cannot move it (brief: minSdk 24).
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasKeystoreProperties) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // R8 shrinking & resource stripping (FR-REL-03).
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            if (hasKeystoreProperties) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

dependencies {
    // The only dependency of our own: the Play Integrity check before a scan
    // (PlayIntegrity.kt). Pinned; needs the owner's approval to add or bump.
    implementation("com.google.android.play:integrity:1.7.0")
}

flutter {
    source = "../.."
}
