# Keep Flutter embedding & plugin bridge classes
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep IronLog Android host, services, receivers & 3D OpenGL ES player
-keep class com.ironlog.app.** { *; }
-keep class app.talktofit.exerciseplayer.** { *; }

# Keep flutter_local_notifications scheduled receivers & Gson payloads
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature,InnerClasses,EnclosingMethod,*Annotation*

# Optional Play Core classes referenced by Flutter's PlayStoreDeferredComponentManager
-dontwarn com.google.android.play.core.**
-dontwarn javax.annotation.**
