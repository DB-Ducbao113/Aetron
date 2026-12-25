import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use(keystoreProperties::load)
}
val hasReleaseSigning = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { key -> !keystoreProperties.getProperty(key).isNullOrEmpty() }
val allowDebugSigning = providers.environmentVariable("AETRON_ALLOW_DEBUG_SIGNING").orNull == "true"
val fieldTestBuild = providers.environmentVariable("AETRON_FIELD_TEST_BUILD").orNull == "true"

androidComponents {
    beforeVariants(selector().withBuildType("release")) { variant ->
        variant.enable = !fieldTestBuild && (hasReleaseSigning || allowDebugSigning)
    }
}

android {
    namespace = "com.aetron.app"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = if (fieldTestBuild) "com.aetron.app.fieldrc" else "com.aetron.app"
        manifestPlaceholders["aetronAppLabel"] = if (fieldTestBuild) "Aetron Field RC" else "@string/app_name"
        manifestPlaceholders["aetronAuthScheme"] = if (fieldTestBuild) "com.aetron.app.fieldrc" else "io.supabase.flutter"
        manifestPlaceholders["aetronCleartext"] = fieldTestBuild.toString()
        multiDexEnabled = true
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasReleaseSigning) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        getByName("release") {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            signingConfig = if (hasReleaseSigning) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
