# Keep generic signatures for Gson TypeToken usage
-keepattributes *Annotation*,Signature

# Keep flutter_local_notifications classes
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.dexterous.** { *; }

# Keep Gson types and TypeToken specializations
-keep class com.google.gson.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken { *; }

# (Optional) WorkManager/Gson safety
-dontwarn com.google.gson.**
-dontwarn androidx.work.impl.background.systemjob.SystemJobService
