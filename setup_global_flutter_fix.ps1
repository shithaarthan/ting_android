# PowerShell script to set up global fix for Flutter projects with spaces in username
# This script sets up automatic APK copying to C:/temp for all Flutter projects

Write-Host "Setting up global Flutter build fix for paths with spaces..." -ForegroundColor Cyan
Write-Host ""

# Get Gradle user home directory
$gradleUserHome = if ($env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME } else { "$env:USERPROFILE\.gradle" }
$initScriptsDir = Join-Path $gradleUserHome "init.d"

Write-Host "Gradle user home: $gradleUserHome" -ForegroundColor Yellow
Write-Host "Init scripts directory: $initScriptsDir" -ForegroundColor Yellow
Write-Host ""

# Create init.d directory if it doesn't exist
if (-not (Test-Path $initScriptsDir)) {
    New-Item -ItemType Directory -Path $initScriptsDir -Force | Out-Null
    Write-Host "Created init.d directory" -ForegroundColor Green
}

# Create global init script
$initScript = @'
// Global Gradle init script to fix Flutter build paths with spaces
// Automatically copies APK to C:/temp after build

gradle.projectsLoaded {
    rootProject.allprojects {
        afterEvaluate { project ->
            if (project.plugins.hasPlugin('com.android.application')) {
                // Register task to copy APK to safe location
                project.tasks.register('copyReleaseApkToTemp') {
                    doLast {
                        def apkFile = project.file("${project.buildDir}/outputs/flutter-apk/app-release.apk")
                        def targetDir = project.file("C:/temp")
                        
                        if (!targetDir.exists()) {
                            targetDir.mkdirs()
                        }
                        
                        if (apkFile.exists()) {
                            project.copy {
                                from apkFile
                                into targetDir
                                rename { "app-release.apk" }
                            }
                            println "APK automatically copied to C:/temp/app-release.apk"
                            println "  Size: ${apkFile.length() / 1024 / 1024} MB"
                        } else {
                            println "APK not found at ${apkFile.absolutePath}"
                        }
                    }
                }
                
                // Make copy task run after assembleRelease
                project.tasks.named('assembleRelease') {
                    finalizedBy 'copyReleaseApkToTemp'
                }
            }
        }
    }
}
'@

$initScriptPath = Join-Path $initScriptsDir "flutter-apk-copy.gradle"
$initScript | Out-File -FilePath $initScriptPath -Encoding UTF8

Write-Host "✓ Created global Gradle init script: $initScriptPath" -ForegroundColor Green
Write-Host ""

# Create template for project-specific build.gradle.kts
$templateScript = @'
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
'@

$templatePath = Join-Path $PSScriptRoot "flutter_build_template.gradle.kts"
$templateScript | Out-File -FilePath $templatePath -Encoding UTF8

Write-Host "✓ Created template file: $templatePath" -ForegroundColor Green
Write-Host ""

Write-Host "Setup complete!" -ForegroundColor Green
Write-Host ""
Write-Host "The global fix is now active for all Flutter projects." -ForegroundColor Cyan
Write-Host "Every time you build a release APK, it will automatically be copied to C:/temp/app-release.apk" -ForegroundColor Cyan
Write-Host ""
Write-Host "For existing projects, you can also add the template code to:" -ForegroundColor Yellow
Write-Host "  android/app/build.gradle.kts" -ForegroundColor Yellow
Write-Host ""
Write-Host "Template saved to: $templatePath" -ForegroundColor Yellow

