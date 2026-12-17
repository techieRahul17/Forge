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
// universal_ble expects the Kotlin support built into Android Gradle Plugin 9.
// Until this project moves to 9, that module needs the plugin applied for it.
subprojects {
    if (name == "universal_ble") pluginManager.apply("org.jetbrains.kotlin.android")
}
subprojects {
    project.evaluationDependsOn(":app")
}
// Plugins we do not own still compile for Java 8 and use deprecated Android
// APIs. Their compiler chatter is not ours to fix, so keep the build log clean.
subprojects {
    tasks.withType<JavaCompile>().configureEach {
        options.isWarnings = false
        options.compilerArgs.addAll(listOf("-Xlint:-options", "-Xlint:-deprecation", "-Xlint:-unchecked", "-XDsuppressNotes"))
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
