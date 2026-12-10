# Keep Flutter engine & plugin reflection classes while obfuscating app code
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}
-dontwarn io.flutter.embedding.**
-repackageclasses 'o'
-allowaccessmodification
