plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}


val storeFilePath = System.getenv("FRAMELAB_STORE_FILE")?.takeIf { it.isNotBlank() }
val storePasswordValue = System.getenv("FRAMELAB_STORE_PASSWORD")?.takeIf { it.isNotBlank() }
val keyAliasValue = System.getenv("FRAMELAB_KEY_ALIAS")?.takeIf { it.isNotBlank() }
val keyPasswordValue = System.getenv("FRAMELAB_KEY_PASSWORD")?.takeIf { it.isNotBlank() }
val requireStoreSigning = when (System.getenv("FRAMELAB_REQUIRE_STORE_SIGNING")?.trim()?.lowercase()) {
    null, "false" -> false
    "true" -> true
    else -> throw GradleException("FRAMELAB_REQUIRE_STORE_SIGNING must be true or false when set.")
}

val hasStoreSigning =
    storeFilePath != null &&
        storePasswordValue != null &&
        keyAliasValue != null &&
        keyPasswordValue != null &&
        file(storeFilePath).let { it.isFile && it.canRead() }

if (requireStoreSigning && !hasStoreSigning) {
    throw GradleException(
        "Store signing required: provide FRAMELAB_STORE_FILE, FRAMELAB_STORE_PASSWORD, " +
            "FRAMELAB_KEY_ALIAS and FRAMELAB_KEY_PASSWORD with a readable keystore."
    )
}

android {
    namespace = "com.framelab.framelab"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.riccardopinato.framelab"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("storeRelease") {
            if (requireStoreSigning) {
                storeFile = file(checkNotNull(storeFilePath))
                storePassword = checkNotNull(storePasswordValue)
                keyAlias = checkNotNull(keyAliasValue)
                keyPassword = checkNotNull(keyPasswordValue)
            }
        }
    }

    buildTypes {
        release {
            // Only explicit Store mode may select a Store key. Preview artifacts
            // use the debug key, even if a developer's shell has Store credentials.
            signingConfig =
                if (requireStoreSigning) {
                    signingConfigs.getByName("storeRelease")
                } else {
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

flutter {
    source = "../.."
}
