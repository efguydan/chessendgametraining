import org.gradle.api.tasks.testing.AbstractTestTask
import org.jetbrains.kotlin.gradle.targets.jvm.tasks.KotlinJvmTest
import org.jetbrains.kotlin.gradle.targets.native.tasks.KotlinNativeTest

plugins {
    alias(libs.plugins.kotlinMultiplatform)
    alias(libs.plugins.kotlinSerialization)
    alias(libs.plugins.metro)
    alias(libs.plugins.skie)
}

kotlin {
    explicitApi()

    // Runs the tests quickly, and keeps the common code free of iOS assumptions until Android joins.
    jvm()
    listOf(iosArm64(), iosSimulatorArm64()).forEach { target ->
        target.binaries.framework {
            baseName = "EndgameCore"
            isStatic = true
            binaryOption("bundleId", "me.efedaniel.chessendgames.core")
        }
    }

    sourceSets {
        all {
            languageSettings.optIn("kotlin.experimental.ExperimentalObjCName")
        }
        matching { it.name.endsWith("Test") }.configureEach {
            languageSettings.optIn("kotlinx.coroutines.ExperimentalCoroutinesApi")
        }
        commonMain.dependencies {
            // api: StateFlow is part of the stores' public API.
            api(libs.kotlinx.coroutines.core)
            implementation(libs.androidx.datastore.preferencesCore)
            implementation(libs.kotlinx.serialization.json)
            implementation(libs.ktor.client.core)
            implementation(libs.okio)
        }
        commonTest.dependencies {
            implementation(libs.kotlin.test)
            implementation(libs.kotlinx.coroutines.test)
            implementation(libs.ktor.client.mock)
            implementation(libs.okio.fakefilesystem)
        }
        iosMain.dependencies {
            implementation(libs.ktor.client.darwin)
        }
    }
}

skie {
    analytics {
        enabled.set(false)
    }
}

// Tests read the positions where upstream keeps them, so there is only ever one copy.
val positions = rootProject.layout.projectDirectory.dir("../code/src/static")
tasks.withType<AbstractTestTask>().configureEach {
    inputs.files(positions.file("endgamedatabase.json"), positions.file("checkmate.json"))
        .withPropertyName("positions")
        .withPathSensitivity(PathSensitivity.NONE)
    when (this) {
        is KotlinJvmTest -> environment("POSITIONS_DIR", positions.asFile.path)
        // simctl hands variables with this prefix to the process it starts.
        is KotlinNativeTest -> environment("SIMCTL_CHILD_POSITIONS_DIR", positions.asFile.path)
    }
}
