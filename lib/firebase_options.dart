import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase options for the `awalk-145dc` ("Afterphive") project across Web, Android & iOS.
class DefaultFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBe93H_z37r24DxC5D77RrzcQnekwooXHY',
    appId: '1:585524272623:web:c3ca768aa22bb1c8652a1a',
    messagingSenderId: '585524272623',
    projectId: 'awalk-145dc',
    authDomain: 'awalk-145dc.firebaseapp.com',
    storageBucket: 'awalk-145dc.firebasestorage.app',
    measurementId: 'G-4NSHK40YX0',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBct4dCZh91zoYFjPHpVU57qNVTLjqeCsg',
    appId: '1:585524272623:android:9c7f16fc45b3d9fd652a1a',
    messagingSenderId: '585524272623',
    projectId: 'awalk-145dc',
    storageBucket: 'awalk-145dc.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyB5lzBd8HR3EHQfCfJOi8zmn0BvwYaJpdQ',
    appId: '1:585524272623:ios:67b1df1aefde8306652a1a',
    messagingSenderId: '585524272623',
    projectId: 'awalk-145dc',
    storageBucket: 'awalk-145dc.firebasestorage.app',
    iosClientId:
        '585524272623-jpn4a5qkq21govb5js68icojun46u4s7.apps.googleusercontent.com',
    iosBundleId: 'com.afterphive.app',
  );

  static FirebaseOptions? get currentPlatformOrNull {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return ios;
      default:
        return null;
    }
  }
}
