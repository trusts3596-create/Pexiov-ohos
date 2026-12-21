// HarmonyOS bridge module: compiles the shared Kotlin modules into libkn.so for
// HarmonyOS and exports the facade API to ArkTS through akinterop (@KNExport*).
plugins {
    alias(libs.plugins.kotlinMultiplatform)
    alias(libs.plugins.kotlinSerialization)
    alias(libs.plugins.akinterop)
}

kotlin {
    ohosArm64 {
        binaries {
            sharedLib {
                baseName = "kn"
            }
        }
        compilations.forEach {
            it.compileTaskProvider.configure {
                compilerOptions {
                    optIn.addAll(
                        "kotlinx.cinterop.ExperimentalForeignApi",
                        "kotlin.experimental.ExperimentalNativeApi",
                    )
                }
            }
        }
    }

    sourceSets {
        val commonMain by getting {
            dependencies {
                implementation(project(":core"))
                implementation(project(":models"))
                implementation(project(":pixiv-api"))
                implementation(project(":repository"))
                implementation(project(":translation"))
                implementation(project(":download"))
                implementation(libs.kotlinx.coroutines.core)
                implementation(libs.kotlinx.serialization.json)
            }
        }
        val ohosArm64Main by getting {
            dependencies {
                implementation(libs.kotlinx.coroutines.core)
            }
        }
    }
}

ffi {
    dtsOutput.set(rootProject.projectDir.resolve("../harmony/entry/src/main/cpp/types/libentry/ffi_export.d.ts"))
    debugSoOutputDir.set(rootProject.projectDir.resolve("../harmony/entry/libs/arm64-v8a"))
    releaseSoOutputDir.set(rootProject.projectDir.resolve("../harmony/entry/libs/arm64-v8a"))
}
