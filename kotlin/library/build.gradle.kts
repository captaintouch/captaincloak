plugins {
    id("org.jetbrains.kotlin.jvm") version "2.0.21"
}

group = "com.captaintouch.captaincloak"
version = "0.1.0"

repositories {
    mavenCentral()
}

kotlin {
    jvmToolchain(21)
}

dependencies {
    testImplementation(kotlin("test"))
}

tasks.test {
    useJUnitPlatform()
}
