import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The permanent signing key is kept outside this project, so that it is never
// shared together with the code. FAMILY_BOOK_KEY can name another folder.
val keyFolder = File(System.getenv("FAMILY_BOOK_KEY") ?: "C:/dev/family-book-key")
val keyFile = File(keyFolder, "key.properties")

android {
    namespace = "home.familybook.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // Some libraries bring parts for every kind of chip. Keep only the kinds this
    // build is for, so the app can't be installed where it would not start.
    packaging {
        jniLibs {
            val wanted = (project.findProperty("target-platform") as String?)?.split(",")
            if (wanted != null) {
                if ("android-arm" !in wanted) excludes += "lib/armeabi-v7a/**"
                if ("android-arm64" !in wanted) excludes += "lib/arm64-v8a/**"
                if ("android-x64" !in wanted) excludes += "lib/x86_64/**"
            }
        }
    }

    defaultConfig {
        applicationId = "home.familybook.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyFile.exists()) {
            create("family") {
                val key = Properties().apply { keyFile.inputStream().use { load(it) } }
                storeFile = File(keyFolder, key.getProperty("storeFile"))
                keyAlias = key.getProperty("keyAlias")
                storePassword = key.getProperty("password")
                keyPassword = key.getProperty("password")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("family")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("com.google.android.gms:play-services-auth:22.0.0")
    implementation("androidx.appcompat:appcompat:1.7.1")
}

// Without the key a release would come out unsigned and not install. Say so.
gradle.taskGraph.whenReady {
    if (!keyFile.exists() && allTasks.any { it.name == "assembleRelease" }) {
        throw GradleException("The signing key is missing: $keyFile")
    }
}

flutter {
    source = "../.."
}
