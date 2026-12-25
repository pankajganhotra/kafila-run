# Flutter / embedding
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Keep annotations
-keepattributes *Annotation*

# The ads SDK brings WorkManager, whose Room database is created by reflection. R8 strips its constructor and the app dies on launch.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
