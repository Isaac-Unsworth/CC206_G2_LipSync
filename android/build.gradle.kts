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

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// Some Flutter plugins (e.g. file_picker 8.x) hard-code an old compileSdk (34),
// but newer transitive deps like flutter_plugin_android_lifecycle require 36+.
// finalizeDsl runs after each plugin's own build.gradle, so this safely raises
// (never lowers) their compileSdk. It does not change minSdk/targetSdk.
// CUSTOMIZE: bump minPluginCompileSdk if a future plugin demands a newer API.
val minPluginCompileSdk = 36
subprojects {
    pluginManager.withPlugin("com.android.library") {
        extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension> {
            finalizeDsl { android ->
                if ((android.compileSdk ?: 0) < minPluginCompileSdk) {
                    android.compileSdk = minPluginCompileSdk
                }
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
