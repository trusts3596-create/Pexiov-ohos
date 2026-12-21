// HarmonyOS bridge module: compiles the shared Kotlin modules into libkn.so for
// HarmonyOS (arm64 + x86_64) and exports the facade API to ArkTS through akinterop (@KNExport*).
plugins {
    alias(libs.plugins.kotlinMultiplatform)
    alias(libs.plugins.kotlinSerialization)
    alias(libs.plugins.akinterop)
}

kotlin {
    listOf(ohosArm64(), ohosX64()).forEach { target ->
        target.binaries {
            sharedLib {
                baseName = "kn"
            }
        }
        target.compilations.forEach {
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
        // KGP 2.4 compiles each source set as a separate -Xfragment-sources fragment, so the bridge
        // entry must live in the platform source sets (which see the per-target KSP output) rather
        // than in the intermediate ohosMain source set.
        val ohosArm64Main by getting {
            kotlin.srcDir("src/ohosShared/kotlin")
            dependencies {
                implementation(libs.kotlinx.coroutines.core)
            }
        }
        val ohosX64Main by getting {
            kotlin.srcDir("src/ohosShared/kotlin")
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
