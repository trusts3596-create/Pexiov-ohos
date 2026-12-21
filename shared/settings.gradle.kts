// Pexiov HarmonyOS shared (KMP) build.
// This is an independent Gradle build so that the upstream Android project
// (repo root build.gradle.kts / settings.gradle.kts / app/) stays untouched.
pluginManagement {
    repositories {
        maven("https://maven.eazytec-cloud.com/nexus/repository/maven-public/")
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        maven("https://maven.eazytec-cloud.com/nexus/repository/maven-public/")
    }
}

rootProject.name = "pexiov-shared"

include(":core")
include(":models")
include(":pixiv-api")
include(":repository")
include(":translation")
include(":download")
include(":ohos-bridge")
