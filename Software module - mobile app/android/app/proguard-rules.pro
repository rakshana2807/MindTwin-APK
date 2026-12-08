# Keep Flutter Secure Storage plugin and all cipher implementations/enums
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keepclassmembers enum com.it_nomads.fluttersecurestorage.ciphers.* {
    public static **[] values();
    public static ** valueOf(java.lang.String);
    *;
}

# Keep AndroidX Security Crypto classes referenced by flutter_secure_storage
-keep class androidx.security.crypto.** { *; }
