import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The key for published versions lives outside the repository. Without it a release build
// uses the debug key, which is fine for a phone of your own.
val keyFile = File(System.getProperty("user.home"), "keys/durchblick/key.properties")
val key = Properties().apply { if (keyFile.exists()) keyFile.inputStream().use { load(it) } }

android {
    namespace = "io.github.kungfubrot.durchblick"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.kungfubrot.durchblick"
        // Android 8, for the adaptive icon
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyFile.exists()) {
            create("release") {
                storeFile = file(key.getProperty("storeFile"))
                storePassword = key.getProperty("storePassword")
                keyAlias = key.getProperty("keyAlias")
                keyPassword = key.getProperty("keyPassword")
            }
        }
    }

    // Compressed libraries make the download from GitHub smaller.
    packaging { jniLibs { useLegacyPackaging = true } }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (keyFile.exists()) "release" else "debug")
        }
    }
}

// The published app is for ARM phones, which are practically all. x86 is for emulators.
androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        listOf("x86", "x86_64").forEach { variant.packaging.jniLibs.excludes.add("lib/$it/**") }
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
