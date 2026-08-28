pluginManagement {
    repositories {
        google()
        gradlePluginPortal()
        mavenCentral()
    }
}

dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "captaincloak-demo"

// The library is a standalone Kotlin/JVM Gradle build (see ../library) — no Android dependency,
// so it builds and tests without the Android SDK. This composite-build reference lets the app
// depend on it as `com.captaintouch.captaincloak:captaincloak-library` without duplicating it
// as a subproject here.
includeBuild("../library")
