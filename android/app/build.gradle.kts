import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The release key comes from the environment (GitHub Actions) or from
// android/key.properties (local). Git ignores both the key and that file.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val keystorePath: String? =
    System.getenv("ANDROID_KEYSTORE_PATH") ?: keyProperties.getProperty("storeFile")
val keystorePassword: String? =
    System.getenv("ANDROID_KEYSTORE_PASSWORD") ?: keyProperties.getProperty("storePassword")

android {
    namespace = "io.github.jithendra95.yakada"
    compileSdk = 36
    // NDK releases are backward compatible with every plugin in pubspec.yaml.
    ndkVersion = "29.0.13113456"

    compileOptions {
        // flutter_local_notifications needs java.time on old Android versions.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        applicationId = "io.github.jithendra95.yakada"
        multiDexEnabled = true
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystorePath != null) {
            create("release") {
                storeFile = file(keystorePath)
                storePassword = keystorePassword
                keyAlias = "release"
                keyPassword = keystorePassword
            }
        }
    }

    buildTypes {
        release {
            // Without a release key, a local build falls back to the debug key.
            signingConfig = signingConfigs.getByName(if (keystorePath != null) "release" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_11
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
