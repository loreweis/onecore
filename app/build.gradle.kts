plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val onecoreVersionName = (findProperty("oncoreVersionName") as String?) ?: "26.11.9-onering"
val onecoreVersionCode = (findProperty("oncoreVersionCode") as String?)?.toInt() ?: 261109

android {
    namespace = "org.onecore.plugin"
    compileSdk = 35

    defaultConfig {
        applicationId = "org.onecore.plugin"
        minSdk = 21
        targetSdk = 35
        versionCode = onecoreVersionCode
        versionName = onecoreVersionName
    }

    signingConfigs {
        create("release") {
            storeFile = file("release.keystore")
            storePassword = System.getenv("KEYSTORE_PASS") ?: ""
            keyAlias = System.getenv("ALIAS_NAME") ?: "onecore"
            keyPassword = System.getenv("ALIAS_PASS") ?: System.getenv("KEYSTORE_PASS") ?: ""
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            signingConfig = signingConfigs.getByName("release")
        }
        debug {
            signingConfig = signingConfigs.getByName("release")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    splits {
        abi {
            isEnable = true
            reset()
            include("armeabi-v7a", "arm64-v8a", "x86", "x86_64")
            isUniversalApk = true
        }
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }
}
