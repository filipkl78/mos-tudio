plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "pl.mostudio.kasa"
    compileSdk = 35

    defaultConfig {
        applicationId = "pl.mostudio.kasa"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
    }
    testOptions {
        unitTests {
            isIncludeAndroidResources = true
            all { it.maxHeapSize = "2g" }
        }
    }
    androidResources {
        // Model rozpoznawania owoców musi leżeć w APK bez kompresji (ML Kit czyta go bezpośrednio)
        noCompress += "tflite"
    }
    packaging {
        // Biblioteki ML Kit (rozpoznawanie kodów i owoców) są duże — w pliku APK trzymamy je skompresowane,
        // żeby plik do przesłania na tablet był mniejszy (Android rozpakuje je przy instalacji).
        jniLibs {
            useLegacyPackaging = true
        }
        resources {
            excludes += setOf("META-INF/INDEX.LIST", "META-INF/{AL2.0,LGPL2.1}", "META-INF/io.netty.versions.properties")
        }
    }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2024.12.01")
    implementation(composeBom)

    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.7")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-core")
    implementation("androidx.compose.ui:ui-tooling-preview")
    debugImplementation("androidx.compose.ui:ui-tooling")
    debugImplementation("androidx.compose.ui:ui-test-manifest")

    // Testy na komputerze (Robolectric): logika kasy, serwer panelu i zrzuty ekranów
    testImplementation("junit:junit:4.13.2")
    // Prawdziwe org.json do testów bez Robolectric (android.jar ma tylko atrapy tych klas).
    testImplementation("org.json:json:20240303")
    testImplementation("org.robolectric:robolectric:4.14.1") {
        // Silnik grafiki natywnej (duży plik) nie jest potrzebny do testów logiki i serwera
        exclude(group = "org.robolectric", module = "nativeruntime-dist-compat")
    }
    testImplementation("androidx.test:core:1.6.1")
    testImplementation("androidx.test.ext:junit:1.2.1")
    testImplementation("androidx.compose.ui:ui-test-junit4")

    // Skaner kodów kreskowych: kamera + rozpoznawanie kodów na urządzeniu
    val camerax = "1.4.1"
    implementation("androidx.camera:camera-camera2:$camerax")
    implementation("androidx.camera:camera-lifecycle:$camerax")
    implementation("androidx.camera:camera-view:$camerax")
    implementation("com.google.mlkit:barcode-scanning:17.3.0")
    // Rozpoznawanie owoców i warzyw: własny model (EfficientNet-Lite0) uruchamiany na tablecie
    implementation("com.google.mlkit:image-labeling-custom:17.0.3")

    // Rysowanie kodów kreskowych (bony, paragony) i kodów QR (e-paragon)
    implementation("com.google.zxing:core:3.5.3")

    // Panel sklepu w przeglądarce: serwer HTTP + WebSocket działający na tablecie
    val ktor = "3.0.3"
    implementation("io.ktor:ktor-server-core:$ktor")
    implementation("io.ktor:ktor-server-cio:$ktor")
    implementation("io.ktor:ktor-server-websockets:$ktor")
}
