import com.android.build.api.variant.FilterConfiguration
import java.util.Properties

// Per-ABI version codes (F-Droid's required scheme): base versionCode ×10 +
// ABI offset → base 24 = 241 (armeabi-v7a), 242 (arm64-v8a), 243 (x86_64).
val abiCodes = mapOf("armeabi-v7a" to 1, "arm64-v8a" to 2, "x86_64" to 3)

// Read version directly from ../pubspec.yaml (rootProject is android/) to avoid
// Flutter 3.50+ computing versionCode from versionName instead of the pubspec
// build number. This guarantees the F-Droid ABI split scheme (%c * 10 + {1,2,3})
// produces correct codes regardless of how the Flutter plugin derives versionCode.
val pubspecFile = rootProject.file("../pubspec.yaml")
val pubspecVersionLine = if (pubspecFile.exists()) {
    pubspecFile.readLines().firstOrNull { it.trimStart().startsWith("version:") }
} else {
    null
}
val pubspecVersionName = pubspecVersionLine
    ?.substringAfter(':')
    ?.substringBefore('+')
    ?.trim()
    ?: "1.0.0"
val pubspecBuildNumber = pubspecVersionLine
    ?.substringAfterLast('+')
    ?.trim()
    ?.toIntOrNull()
    ?: 1

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("org.jetbrains.kotlin.plugin.compose")
}

// Release signing credentials live in android/key.properties (gitignored).
// When present, release builds are signed with the real store key; otherwise
// they fall back to the debug key so `flutter run --release` keeps working in
// local/dev environments.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.devparadise.nook"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications (Android) requires core library
        // desugaring for java.time APIs on older minSdk levels.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.devparadise.nook"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = 36
        versionCode = pubspecBuildNumber
        versionName = pubspecVersionName
    }

    buildFeatures {
        compose = true
    }

    testOptions {
        unitTests.isIncludeAndroidResources = true
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Sign with the real release key when configured, else debug.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }
}

dependencies {
    // Required by flutter_local_notifications (core library desugaring).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")

    // Jetpack Glance + Compose for redesigned Android home-screen widgets.
    implementation("androidx.glance:glance-appwidget:1.2.0")
    implementation("androidx.glance:glance-material3:1.2.0")
    implementation(platform("androidx.compose:compose-bom:2025.05.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.10.1")

    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.14.1")
    testImplementation("androidx.test:core:1.6.1")
    testImplementation("androidx.glance:glance-testing:1.2.0")
    testImplementation("androidx.glance:glance-appwidget-testing:1.2.0")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// F-Droid/Play ABI split version codes, matching the `%c * 10 + {1,2,3}` scheme:
// base versionCode 24 → 241 (armeabi-v7a), 242 (arm64-v8a), 243 (x86_64).
//
// Since Flutter 3.50+, FlutterPlugin.kt configures split versionCodes in its own
// `androidComponents.onVariants` callback (`abi * 1000 + base`). Registering our
// `androidComponents.onVariants` block here (after `plugins { id("dev.flutter.flutter-gradle-plugin") }`)
// runs after the plugin's callback so our `%c * 10 + offset` value wins.
androidComponents {
    onVariants { variant ->
        val baseCode = pubspecBuildNumber
        variant.outputs.forEach { output ->
            val abi = output.filters.find {
                it.filterType == FilterConfiguration.FilterType.ABI
            }?.identifier
            val abiVersionCode = abiCodes[abi]
            if (abiVersionCode != null) {
                output.versionCode.set(baseCode * 10 + abiVersionCode)
            }
        }
    }
}

flutter {
    source = "../.."
}
