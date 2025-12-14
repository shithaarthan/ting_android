// Add this to android/app/build.gradle.kts in any Flutter project
// This ensures APK is copied to C:/temp after build (fixes path issues with spaces)

tasks.register("copyReleaseApkToTemp") {
    doLast {
        val apkFile = file("${project.buildDir}/outputs/flutter-apk/app-release.apk")
        val targetDir = file("C:/temp")
        
        if (!targetDir.exists()) {
            targetDir.mkdirs()
        }
        
        if (apkFile.exists()) {
            copy {
                from(apkFile)
                into(targetDir)
                rename { "app-release.apk" }
            }
            println("APK automatically copied to C:/temp/app-release.apk")
            println("  Size: ${apkFile.length() / 1024 / 1024} MB")
        } else {
            println("APK not found at ${apkFile.absolutePath}")
        }
    }
}

tasks.named("assembleRelease") {
    finalizedBy("copyReleaseApkToTemp")
}

