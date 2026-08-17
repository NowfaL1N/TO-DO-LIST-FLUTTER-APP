# Keep Flutter Android engine classes
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.provider.** { *; }

# Ignore warnings for Play Store deferred components not present in app
-dontwarn com.google.android.play.core.**

# Keep Sqflite native and model bindings
-keep class com.tekartik.sqflite.** { *; }

# Keep Local Notifications and Timezone reflection classes
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.jakewharton.threetenabp.** { *; }

# Keep Image Picker plugin bindings
-keep class io.flutter.plugins.imagepicker.** { *; }
