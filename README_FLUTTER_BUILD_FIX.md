# Global Flutter Build Fix for Paths with Spaces

This fix automatically copies release APKs to `C:/temp/app-release.apk` to avoid path issues when your username contains spaces.

## Quick Setup (One-Time)

Run the setup script:

```powershell
.\setup_global_flutter_fix.ps1
```

This will:
1. Create a global Gradle init script that works for ALL Flutter projects
2. Automatically copy APKs to `C:/temp` after every build
3. Create a template file for manual setup if needed

## How It Works

### Global Fix (Automatic)
- A Gradle init script is placed in `%USERPROFILE%\.gradle\init.d\`
- This script automatically applies to ALL Flutter projects
- No need to modify individual projects

### Project-Specific Fix (Optional)
If you want to add it to a specific project, add this to `android/app/build.gradle.kts`:

```kotlin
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
            println("✓ APK automatically copied to C:/temp/app-release.apk")
        }
    }
}

tasks.named("assembleRelease") {
    finalizedBy("copyReleaseApkToTemp")
}
```

## Usage

After setup, simply build your APK as usual:

```bash
flutter build apk --release
```

The APK will automatically be copied to `C:/temp/app-release.apk` after the build completes.

## Benefits

- ✅ Works for ALL Flutter projects automatically
- ✅ No need to modify each project individually
- ✅ Avoids path issues with spaces in username
- ✅ Consistent APK location for easy access
- ✅ No manual copying needed

## Troubleshooting

If the automatic copy doesn't work:

1. Check that the init script exists: `%USERPROFILE%\.gradle\init.d\flutter-apk-copy.gradle`
2. Verify `C:/temp` directory exists and is writable
3. Check Gradle build output for any errors
4. For project-specific issues, add the template code directly to `android/app/build.gradle.kts`

