# Proguard/R8 rules to prevent release-mode crashes for Fairbase Connect
# Especially for ffmpeg_kit_flutter_new and Firebase

# Keep FFmpegKit classes
-keep class com.arthenica.ffmpegkit.** { *; }
-keep class com.antonkarpenko.ffmpegkit.** { *; }
-keep class org.ffmpeg.** { *; }
-dontwarn com.arthenica.ffmpegkit.**
-dontwarn com.antonkarpenko.ffmpegkit.**
-dontwarn org.ffmpeg.**

# Keep all native methods and JNI
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep Firebase classes
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# Keep Flutter Pigeon and platform channel classes
-keep class dev.flutter.pigeon.** { *; }
-keep class io.flutter.plugin.** { *; }
-dontwarn dev.flutter.pigeon.**
-dontwarn io.flutter.plugin.**
