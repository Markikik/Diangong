pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}

include(":app")

// CI 诊断：构建失败原因打成 GitHub annotation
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
