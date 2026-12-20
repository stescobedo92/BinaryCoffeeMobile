# ML Kit creates these classes by name. Without their constructors, which R8
# removes, translating fails only in release builds.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
}
