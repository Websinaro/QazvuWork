# WebRTC is called from native code; keep it in release builds.
-keep class org.webrtc.** { *; }
-keep class com.cloudwebrtc.webrtc.** { *; }
