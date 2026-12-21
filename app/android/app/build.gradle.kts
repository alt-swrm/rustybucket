import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.rustybucket.app"
    compileSdk = 37
    ndkVersion = "29.0.14206865"

    compileOptions {
        // Required by flutter_local_notifications (scheduled notifications).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.rustybucket.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Release signing key: CI passes RB_KEYSTORE_FILE / RB_KEYSTORE_PASSWORD /
    // RB_KEY_ALIAS (/ RB_KEY_PASSWORD); local builds read android/key.properties
    // (git-ignored). Without either, release builds use the debug key and
    // can't update an installed release.
    val keyProps = Properties().apply {
        val f = rootProject.file("key.properties")
        if (f.exists()) f.inputStream().use { load(it) }
    }
    fun key(env: String, prop: String): String? =
        System.getenv(env)?.takeIf { it.isNotEmpty() } ?: keyProps.getProperty(prop)
    val keystore = key("RB_KEYSTORE_FILE", "storeFile")
    signingConfigs {
        if (keystore != null) {
            create("release") {
                storeFile = file(keystore)
                storePassword = key("RB_KEYSTORE_PASSWORD", "storePassword")
                keyAlias = key("RB_KEY_ALIAS", "keyAlias") ?: "rustybucket"
                keyPassword = key("RB_KEY_PASSWORD", "keyPassword") ?: storePassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (keystore != null) "release" else "debug")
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
    // BiometricPrompt with CryptoObject (Keystore-bound biometric unlock).
    implementation("androidx.biometric:biometric:1.1.0")
    // Google Drive sync: account picker and access tokens.
    implementation("com.google.android.gms:play-services-auth:21.6.0")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
