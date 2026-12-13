import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// Release signing config, loaded from android/key.properties (gitignored —
// never commit real credentials; see RELEASE.md for the file format).
//
// There is deliberately NO fallback to the debug key. A debug-signed
// release build looks like a successful build, installs fine, and is then
// rejected by the Play Store — or worse, ships to testers under a key you
// cannot rotate. Missing or incomplete credentials fail the build instead.
//
// The check runs from `gradle.taskGraph.whenReady` rather than at
// configuration time so that `flutter run` and `flutter test` still work on
// a fresh checkout with no keystore; only a task that actually produces a
// release artifact is blocked.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val requiredKeystoreKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")

if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

/** Null when the keystore is usable, otherwise the reason it is not. */
val keystoreProblem: String? = run {
    if (!keystorePropertiesFile.exists()) {
        return@run "android/key.properties does not exist."
    }
    val missing = requiredKeystoreKeys.filter { keystoreProperties.getProperty(it).isNullOrBlank() }
    if (missing.isNotEmpty()) {
        return@run "android/key.properties is missing: ${missing.joinToString(", ")}."
    }
    val storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
    if (!storeFile.exists()) {
        return@run "Keystore file not found at ${storeFile.absolutePath} " +
            "(storeFile in android/key.properties)."
    }
    null
}
val hasReleaseKeystore = keystoreProblem == null

gradle.taskGraph.whenReady {
    val producesReleaseArtifact = allTasks.any { task ->
        task.name.contains("Release") && task.project.path == ":app"
    }
    if (producesReleaseArtifact && !hasReleaseKeystore) {
        throw GradleException(
            """

            Cannot build a release artifact: no usable upload key.

              $keystoreProblem

            Release builds are never signed with the debug key, so this is a
            hard failure rather than a warning. See RELEASE.md for how to
            create the keystore and write android/key.properties.
            """.trimIndent()
        )
    }
}

android {
    namespace = "com.fynx.app"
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
        applicationId = "com.fynx.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        // Always declared so `buildTypes.release` can reference it at
        // configuration time; only populated when the credentials are
        // actually usable. An unpopulated config is never reached, because
        // the taskGraph check above fails the build first.
        create("release") {
            if (hasReleaseKeystore) {
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")

            // R8: shrink, optimize and obfuscate the Java/Kotlin side. These
            // were off before, which also made the proguardFiles below dead
            // config (audit C4). Dart-side obfuscation is separate — pass
            // --obfuscate --split-debug-info to `flutter build` (RELEASE.md).
            isMinifyEnabled = true
            isShrinkResources = true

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
