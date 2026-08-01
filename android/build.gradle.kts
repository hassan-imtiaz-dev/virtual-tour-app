plugins {
    // Version hata kar sirf plugin IDs likhi hain, Flutter khud handle karega
    id("com.android.application") apply false
    id("com.android.library") apply false
    id("org.jetbrains.kotlin.android") apply false

    // Firebase ke liye version lazmi hai, isay 4.3.15 rehne dein ya 4.4.1 check karein
    id("com.google.gms.google-services") version "4.3.15" apply false
}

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

subprojects {
    afterEvaluate {
        if (project.hasProperty("android")) {
            val android = project.extensions.getByName("android")
            try {
                val getNamespaceMethod = android.javaClass.getMethod("getNamespace")
                val setNamespaceMethod = android.javaClass.getMethod("setNamespace", String::class.java)
                
                if (getNamespaceMethod.invoke(android) == null) {
                    val defaultNamespace = if (project.name == "motion_sensors") {
                        "com.github.aloisdeniel.motion_sensors"
                    } else {
                        // Fallback to a generic namespace based on project name
                        "com.example.${project.name.replace("-", "_").replace(":", ".")}"
                    }
                    setNamespaceMethod.invoke(android, defaultNamespace)
                    println("Setting fallback namespace for ${project.name}: $defaultNamespace")
                }

                // Force JVM 17 for Java
                val compileOptions = android.javaClass.getMethod("getCompileOptions").invoke(android)
                compileOptions.javaClass.getMethod("setSourceCompatibility", Object::class.java).invoke(compileOptions, JavaVersion.VERSION_17)
                compileOptions.javaClass.getMethod("setTargetCompatibility", Object::class.java).invoke(compileOptions, JavaVersion.VERSION_17)
                
                // Force compileSdkVersion 36
                android.javaClass.getMethod("setCompileSdkVersion", Int::class.javaPrimitiveType ?: Int::class.java).invoke(android, 36)
            } catch (e: Exception) {
                // Ignore if methods don't exist
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}


subprojects {
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}