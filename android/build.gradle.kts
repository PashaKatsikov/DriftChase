allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

// ─────────────────────────────────────────────────────────────
// Force every Android library subproject to compile against the
// same compileSdk our app uses (36+). Older plugin releases still
// ship with compileSdk = 34 or 33 while their transitive deps
// (flutter_plugin_android_lifecycle etc.) require 36 — Gradle's
// CheckAarMetadata then aborts. See pitfalls §2.
//
// The `afterEvaluate` override MUST be registered BEFORE the
// `evaluationDependsOn(":app")` block below — otherwise the target
// projects have already been evaluated and Gradle throws
//   Cannot run Project.afterEvaluate(Action) when the project is
//   already evaluated
// See pitfalls §7.
// ─────────────────────────────────────────────────────────────
subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    afterEvaluate {
        extensions
            .findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.apply {
                if ((compileSdk ?: 0) < 36) {
                    compileSdk = 36
                }
            }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
