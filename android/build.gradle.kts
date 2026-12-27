allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

// Align plugin modules to JVM 17 without afterEvaluate (incompatible with
// evaluationDependsOn(":app") — "project is already evaluated").
subprojects {
    tasks.withType<JavaCompile>().configureEach {
        sourceCompatibility = JavaVersion.VERSION_17.toString()
        targetCompatibility = JavaVersion.VERSION_17.toString()
    }
    pluginManager.withPlugin("org.jetbrains.kotlin.android") {
        tasks.withType(
            Class.forName("org.jetbrains.kotlin.gradle.tasks.KotlinCompile") as Class<Task>,
        ).configureEach {
            try {
                val kotlinOptions = javaClass.getMethod("getKotlinOptions").invoke(this)
                kotlinOptions.javaClass
                    .getMethod("setJvmTarget", String::class.java)
                    .invoke(kotlinOptions, "17")
            } catch (_: Throwable) {
                // Ignore modules that already use compilerOptions DSL.
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
