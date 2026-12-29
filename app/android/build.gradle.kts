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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// CI 诊断：构建失败原因打成 GitHub annotation（日志需 admin 权限时也能看）
gradle.buildFinished {
    failure?.let { f ->
        var cur: Throwable? = f
        val parts = mutableListOf<String>()
        while (cur != null && parts.size < 6) {
            parts.add((cur.message ?: cur.javaClass.name).replace("\n", " | ").take(400))
            cur = cur.cause
        }
        println("::error::BUILDFAIL " + parts.joinToString(" <= ").take(1800))
    }
}
