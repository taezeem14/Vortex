# Keep just_audio & AndroidX Media3 / ExoPlayer classes used via reflection
-keep class com.ryanheise.just_audio.** { *; }
-keep class androidx.media3.** { *; }
-dontwarn androidx.media3.**

# Keep WebRTC classes
-keep class org.webrtc.** { *; }
-keep class com.cloudwebrtc.webrtc.** { *; }
-dontwarn org.webrtc.**

# Keep Google Sign-In & Firebase
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.firebase.** { *; }
