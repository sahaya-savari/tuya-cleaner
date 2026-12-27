import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Prefer CI environment variables; fall back to local gitignored android/key.properties.
val localKeyProps = Properties().apply {
    val propsFile = rootProject.file("key.properties")
    if (propsFile.isFile) {
        propsFile.inputStream().use { load(it) }
    }
}
val keystorePath: String? =
    System.getenv("ANDROID_KEYSTORE_PATH")?.takeIf { it.isNotBlank() }
        ?: localKeyProps.getProperty("storeFile")?.takeIf { it.isNotBlank() }
val keystorePassword: String? =
    System.getenv("ANDROID_KEYSTORE_PASSWORD")?.takeIf { it.isNotBlank() }
        ?: localKeyProps.getProperty("storePassword")?.takeIf { it.isNotBlank() }
val keyAliasValue: String? =
    System.getenv("ANDROID_KEY_ALIAS")?.takeIf { it.isNotBlank() }
        ?: localKeyProps.getProperty("keyAlias")?.takeIf { it.isNotBlank() }
val keyPasswordValue: String? =
    System.getenv("ANDROID_KEY_PASSWORD")?.takeIf { it.isNotBlank() }
        ?: localKeyProps.getProperty("keyPassword")?.takeIf { it.isNotBlank() }
val hasReleaseSigning = !keystorePath.isNullOrBlank() &&
    !keystorePassword.isNullOrBlank() &&
    !keyAliasValue.isNullOrBlank() &&
    !keyPasswordValue.isNullOrBlank() &&
    file(keystorePath).isFile

if (!hasReleaseSigning) {
    logger.warn(
        "TUYA RELEASE SIGNING: No release keystore configured (set ANDROID_KEYSTORE_* env vars " +
            "or android/key.properties). Release packaging will fail closed."
    )
}

android {
    namespace = "com.siftix.siftix"
    // AndroidX Core 1.20.0 requires API 37 to compile; runtime support remains API 28+.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        aidl = true
    }

    defaultConfig {
        applicationId = "com.siftix.siftix"
        minSdk = maxOf(flutter.minSdkVersion, 28)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(keystorePath!!)
                storePassword = keystorePassword
                keyAlias = keyAliasValue
                keyPassword = keyPasswordValue
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                null
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

// A release APK must never quietly inherit the debug certificate. Keep local and PR
// debug builds available, but fail when Gradle actually packages a release artifact.
if (!hasReleaseSigning) {
    tasks.configureEach {
        if (name.startsWith("package") && name.contains("Release")) {
            doFirst {
                throw GradleException(
                    "Release packaging requires a configured production keystore. " +
                        "Set ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD, " +
                        "ANDROID_KEY_ALIAS and ANDROID_KEY_PASSWORD."
                )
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

dependencies {
    val shizukuVersion = "13.1.5"
    val media3Version = "1.11.2"
    implementation("dev.rikka.shizuku:api:$shizukuVersion")
    implementation("dev.rikka.shizuku:provider:$shizukuVersion")
    implementation("androidx.media3:media3-transformer:$media3Version")
    implementation("androidx.media3:media3-effect:$media3Version")
    implementation("androidx.media3:media3-common:$media3Version")
    implementation("androidx.core:core:1.20.0")
    // Resolve Media3's transitive Guava to the release fixed for GHSA-xxph-c9ww-hj94.
    implementation("com.google.guava:guava:33.8.0-android")
    // 1.2.0 requires API 29; keep 1.1.0 to preserve the app's API 28 support floor.
    //noinspection GradleDependency
    implementation("androidx.heifwriter:heifwriter:1.1.0")
    implementation("androidx.exifinterface:exifinterface:1.4.2")
    testImplementation("junit:junit:4.13.2")
}
