plugins {
    id("org.jetbrains.kotlin.jvm")
    id("org.jetbrains.kotlin.kapt")
}

dependencies {
    implementation("com.googlecode.ez-vcard:ez-vcard:0.12.2") {
        exclude(group = "org.jsoup", module = "jsoup")
        exclude(group = "org.freemarker", module = "freemarker")
        exclude(group = "com.fasterxml.jackson.core", module = "jackson-core")
    }
    implementation("com.google.zxing:core:3.5.4")
    implementation("javax.inject:javax.inject:1")
    implementation("com.j256.ormlite:ormlite-core:6.1")
    implementation("io.reactivex.rxjava3:rxjava:3.1.12")
    implementation("com.google.code.gson:gson:2.15.0")
    implementation("com.google.dagger:dagger:2.60.1")
    kapt("com.google.dagger:dagger-compiler:2.60.1")
}

kotlin {
    jvmToolchain(17)
    sourceSets.main {
        kotlin.srcDirs("../../vendor/jami-client-android/jami-android/libjamiclient/src/main/kotlin")
    }
}

sourceSets.main {
    java.srcDirs("../../vendor/jami-client-android/jami-android/libjamiclient/src/main/java")
}
