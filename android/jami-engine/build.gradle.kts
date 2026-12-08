import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
    id("com.google.dagger.hilt.android")
    id("com.google.devtools.ksp")
    id("com.google.protobuf")
}

val jamiRoot = rootProject.projectDir.resolve("../vendor/jami-client-android/jami-android")

android {
    namespace = "cx.ring"
    compileSdk = 37
    ndkVersion = "30.0.16248370"

    defaultConfig {
        minSdk = 26
        buildConfigField("String", "APPLICATION_ID", "\"chat.fluffy.fluffychat\"")
        buildConfigField("String", "VERSION_NAME", "\"20261106-01\"")
        buildConfigField("String", "FLAVOR", "\"noPush\"")
        consumerProguardFiles(jamiRoot.resolve("app/proguard-rules.pro"))
        externalNativeBuild {
            cmake {
                arguments += listOf(
                    "-DANDROID_STL=c++_shared",
                    "-DBUILD_CONTRIB=ON",
                    "-DBUILD_EXTRA_TOOLS=OFF",
                    "-DBUILD_TESTING=OFF",
                    "-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=ON",
                    "-DJAMI_JNI=ON",
                    "-DJAMI_JNI_PACKAGEDIR=" + jamiRoot.resolve("libjamiclient/src/main/java"),
                    "-DJAMI_DATADIR=/data/data/chat.fluffy.fluffychat/files"
                )
                abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64")
            }
        }
    }

    buildFeatures {
        viewBinding = true
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            manifest.srcFile(jamiRoot.resolve("app/src/main/AndroidManifest.xml"))
            java.srcDirs(jamiRoot.resolve("app/src/main/java"))
            res.srcDirs(
                jamiRoot.resolve("app/src/main/res"),
                jamiRoot.resolve("app/src/noPush/res")
            )
            assets.srcDirs(jamiRoot.resolve("app/src/main/assets"), rootProject.layout.buildDirectory.dir("generated/jami-collabeditor"))
            jniLibs.srcDirs(jamiRoot.resolve("app/src/main/jniLibs"))
        }
    }

    externalNativeBuild {
        cmake {
            path = file("../../vendor/jami-client-android/daemon/CMakeLists.txt")
            version = "4.1.2"
        }
    }
}

dependencies {
    implementation(project(":jami-core"))
    implementation("org.jetbrains.kotlin:kotlin-stdlib:2.4.21")
    implementation("androidx.core:core-ktx:1.19.1")
    implementation("androidx.appcompat:appcompat:1.8.0")
    implementation("androidx.constraintlayout:constraintlayout:2.2.2")
    implementation("androidx.cardview:cardview:1.0.0")
    implementation("androidx.preference:preference-ktx:1.2.1")
    implementation("androidx.recyclerview:recyclerview:1.4.0")
    implementation("androidx.leanback:leanback:1.2.0")
    implementation("androidx.leanback:leanback-preference:1.2.0")
    implementation("androidx.car.app:app:1.7.0")
    implementation("androidx.tvprovider:tvprovider:1.1.0")
    implementation("androidx.media:media:1.8.0")
    implementation("androidx.sharetarget:sharetarget:1.2.0")
    implementation("androidx.emoji2:emoji2:1.7.0")
    implementation("androidx.viewpager2:viewpager2:1.1.0")
    implementation("androidx.emoji2:emoji2-emojipicker:1.7.0")
    implementation("androidx.lifecycle:lifecycle-viewmodel-ktx:2.11.1")
    implementation("androidx.lifecycle:lifecycle-process:2.11.1")
    implementation("androidx.window:window:1.5.1")
    implementation("androidx.camera:camera-core:1.7.0")
    implementation("androidx.camera:camera-camera2:1.7.0")
    implementation("androidx.camera:camera-lifecycle:1.7.0")
    implementation("androidx.camera:camera-view:1.7.0")
    implementation("com.google.android.material:material:1.14.0")
    implementation("androidx.biometric:biometric:1.1.0")
    implementation("com.google.android.flexbox:flexbox:3.0.0")
    implementation("com.google.protobuf:protobuf-javalite:4.36.2")
    implementation("androidx.annotation:annotation-jvm:1.11.0")
    implementation("com.j256.ormlite:ormlite-android:6.1")
    implementation("com.journeyapps:zxing-android-embedded:4.3.0") { isTransitive = false }
    implementation("com.google.zxing:core:3.5.4")
    implementation("com.google.dagger:hilt-android:2.60.1")
    ksp("com.google.dagger:hilt-android-compiler:2.60.1")
    implementation("com.bumptech.glide:glide:5.0.10")
    ksp("com.github.bumptech.glide:ksp:5.0.10")
    implementation("com.caverock:androidsvg-aar:1.4")
    implementation("io.reactivex.rxjava3:rxandroid:3.0.2")
    implementation("io.reactivex.rxjava3:rxjava:3.1.12")
    implementation("org.osmdroid:osmdroid-android:6.1.20")
    implementation("io.noties.markwon:core:4.6.2")
    implementation("io.noties.markwon:linkify:4.6.2")
    implementation("com.jsibbold:zoomage:1.3.1")
    implementation("com.googlecode.ez-vcard:ez-vcard:0.12.2") {
        exclude(group = "org.freemarker", module = "freemarker")
        exclude(group = "com.fasterxml.jackson.core", module = "jackson-core")
    }
    implementation("org.nanohttpd:nanohttpd:2.3.1")
    implementation("androidx.documentfile:documentfile:1.1.0")
}

sourceSets {
    main {
        proto {
            srcDir(jamiRoot.resolve("app/src/main/proto"))
        }
    }
}

protobuf {
    protoc { artifact = "com.google.protobuf:protoc:4.33.2" }
    generateProtoTasks {
        all().configureEach {
            builtins {
                create("java") { option("lite") }
            }
        }
    }
}

afterEvaluate {
    val cmakeTasks = tasks.matching { it.name.startsWith("buildCMake") }
    tasks.withType<KotlinCompile>().configureEach { dependsOn(cmakeTasks) }
}
