import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ---------------------------------------------------------------------------
// Play App Signing, the right way round:
//   * Google holds the APP SIGNING key (Play generates it on the first upload).
//   * This project holds only the UPLOAD key, in a keystore that is never
//     committed (.gitignore covers *.jks / *.keystore / key.properties).
//   * key.properties (untracked, this directory) names that keystore and holds
//     its passwords. See key.properties.example.
// When key.properties or the keystore it names is missing, the release build
// falls back to the debug key so a fresh clone still builds; that build is NOT
// uploadable and the AAB workflow says so in its log.
// If the upload key is lost, request an upload key reset in Play Console: the
// app signing key stays with Google, so the app keeps updating.
// ---------------------------------------------------------------------------
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties = Properties()
if (keyPropertiesFile.exists()) {
    FileInputStream(keyPropertiesFile).use { keyProperties.load(it) }
}
val uploadStorePath = keyProperties.getProperty("storeFile").orEmpty()
val hasUploadKey =
    keyPropertiesFile.exists() &&
        uploadStorePath.isNotEmpty() &&
        rootProject.file(uploadStorePath).exists()

android {
    namespace = "com.sakina.sakina_mobile"
    // flutter_local_notifications 23.2.0 and androidx.core 1.19.0 both
    // require compiling against API 37 or newer; Flutter 3.50's default is
    // 36, so take the larger of the two. Compile-time only: targetSdk and
    // minSdk are untouched.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications 23 relies on Java 8+ library
        // desugaring for scheduled notifications on older Android
        // versions. Without this the Android build fails to link.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The application id Play will register. It cannot change after the
        // first upload, so it is spelled out here instead of being derived.
        applicationId = "com.sakina.sakina_mobile"
        // flutter_local_notifications 23 needs API 24 or newer.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        // Version code and name come from pubspec.yaml (version: 1.0.0+1).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (hasUploadKey) {
        signingConfigs {
            create("upload") {
                storeFile = rootProject.file(uploadStorePath)
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Upload key when it is present; the debug key only as a fallback
            // for clones that do not have the keystore.
            signingConfig =
                if (hasUploadKey) {
                    signingConfigs.getByName("upload")
                } else {
                    signingConfigs.getByName("debug")
                }
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
