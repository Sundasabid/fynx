import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// Release signing config, loaded from app/keystore.properties (gitignored —
// never commit real credentials). Falls back to debug signing when the
// properties file is missing/still a placeholder, or the keystore file it
// points to doesn't exist yet, so a fresh checkout without a keystore set up
// can still `flutter run --release` / `flutter build appbundle --release`
// without failing — it just won't be Play-Store-uploadable until configured.
val keystorePropertiesFile = project.file("keystore.properties")
val keystoreProperties = Properties()
var hasReleaseKeystore = false
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
    val storeFilePath = keystoreProperties.getProperty("storeFile")
    hasReleaseKeystore = storeFilePath != null &&
        storeFilePath != "CHANGE_ME" &&
        project.file(storeFilePath).exists()
}
if (!hasReleaseKeystore) {
    logger.warn(
        "⚠️  No release keystore configured (android/app/keystore.properties) — " +
            "release builds will be signed with the DEBUG key and are NOT uploadable to Play Store."
    )
}

android {
    namespace = "com.example.app"
    compileSdk = 37 // required by the receive_sharing_intent plugin
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = project.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                // No real keystore yet — see the warning above. Replace with
                // signingConfigs.getByName("release") once keystore.properties
                // has real values (this branch becomes unreachable at that point).
                signingConfigs.getByName("debug")
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
