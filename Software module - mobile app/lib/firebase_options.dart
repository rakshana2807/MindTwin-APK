// FlutterFire configuration for MindTwin AI (existing Firebase project: mindtwin-ai-3df38).
// Web options are sourced directly from the existing MindTwin AI web project configuration.
// Android native configuration uses android/app/google-services.json when present (via
// com.google.gms.google-services) or can be populated here via `flutterfire configure`.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for android - '
          'configure via android/app/google-services.json or rerun flutterfire configure.',
        );
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for iOS - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macOS - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  /// Returns explicit Dart [FirebaseOptions] when configured for the current
  /// platform (such as Flutter Web), or null on native mobile platforms where
  /// platform configuration resources (e.g. google-services.json) are used.
  static FirebaseOptions? get currentPlatformOrNull {
    if (kIsWeb) {
      return web;
    }
    return null;
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBLjG5ls-OdNkvxc5lQl7pRcBvqR2d2w-o',
    appId: '1:432184021020:web:d289a2a9c8636bf72f8fd9',
    messagingSenderId: '432184021020',
    projectId: 'mindtwin-ai-3df38',
    authDomain: 'mindtwin-ai-3df38.firebaseapp.com',
    storageBucket: 'mindtwin-ai-3df38.firebasestorage.app',
  );
}
