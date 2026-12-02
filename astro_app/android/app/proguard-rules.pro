# Agora RTC: classes are called from native code, keep them intact for release (R8) builds.
-keep class io.agora.** { *; }
-dontwarn io.agora.**
