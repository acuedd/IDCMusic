import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "gt.com.acuedd.idcmusic"
    // Compilación contra API 37: la exigen flutter_local_notifications 23 y
    // androidx.core 1.19 (AAR metadata). No cambia el comportamiento: lo fija
    // targetSdk, que sigue en 36 (lo que Play exige desde agosto 2026).
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications (mensaje del día) usa APIs de java.time
        // que en Android < 8 se resuelven con desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "gt.com.acuedd.idcmusic"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            val f = rootProject.file("key.properties")
            if (f.exists()) {
                val props = Properties()
                FileInputStream(f).use { props.load(it) }
                keyAlias = props.getProperty("keyAlias")
                keyPassword = props.getProperty("keyPassword")
                val storePath: String? = props.getProperty("storeFile")
                if (storePath != null) storeFile = file(storePath)
                storePassword = props.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Firma con android/key.properties si existe; si no, con debug
            // para que `flutter run --release` siga funcionando.
            val hasKey = rootProject.file("key.properties").exists()
            signingConfig = if (hasKey) signingConfigs.getByName("release")
                            else signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
    // Ajustes de notificaciones y estado de los controles de reproducción (MainActivity).
    implementation("androidx.core:core-ktx:1.15.0")
    // Requerido por flutter_local_notifications (notificación del mensaje del día).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
