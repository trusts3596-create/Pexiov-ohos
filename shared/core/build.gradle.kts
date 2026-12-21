plugins {
    alias(libs.plugins.kotlinMultiplatform)
}

kotlin {
    ohosArm64()
    ohosX64()

    sourceSets {
        val commonMain by getting {
            dependencies {
                implementation(libs.kotlinx.serialization.json)
            }
        }
        val commonTest by getting {
            dependencies {
                implementation(libs.kotlin.test)
            }
        }
    }
}
