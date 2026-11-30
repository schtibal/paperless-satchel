plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// A test build has an ID and a key of its own. See docs/tools.md.
val testKeystore = System.getenv("SATCHEL_TEST_KEYSTORE").orEmpty()
val testKeystorePassword = System.getenv("SATCHEL_TEST_KEYSTORE_PASSWORD").orEmpty()
val isTestBuild = testKeystore.isNotEmpty()
require(isTestBuild == testKeystorePassword.isNotEmpty()) {
    "Set both SATCHEL_TEST_KEYSTORE and SATCHEL_TEST_KEYSTORE_PASSWORD, or neither."
}

android {
    namespace = "io.github.schtibal.satchel"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Permanent once published. Do not change.
        applicationId = "io.github.schtibal.satchel"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appName"] = "Paperless Satchel"
    }

    signingConfigs {
        if (isTestBuild) {
            create("test") {
                storeFile = file(testKeystore)
                storeType = "pkcs12"
                storePassword = testKeystorePassword
                keyAlias = "satchel-test"
                keyPassword = testKeystorePassword
            }
        }
    }

    buildTypes {
        // Cannot touch the data of a release. Flutter adds the profile build.
        for (name in listOf("debug", "profile")) {
            getByName(name) {
                applicationIdSuffix = ".dev"
                manifestPlaceholders["appName"] = "Satchel Dev"
            }
        }
        release {
            if (isTestBuild) {
                applicationIdSuffix = ".test"
                manifestPlaceholders["appName"] = "Satchel Test"
                signingConfig = signingConfigs.getByName("test")
            } else {
                // Until there is a store key, so that `flutter run --release` works.
                signingConfig = signingConfigs.getByName("debug")
            }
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
