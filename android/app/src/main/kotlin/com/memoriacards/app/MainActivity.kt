package com.memoriacards.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "memoria_native_ad",
            MemoriaNativeAdFactory(this),
        )
        // PRD v3 §8 — tek seferlik IndexedDB migrasyonu için eski Keystore
        // alias'ını kullanan decrypt köprüsü.
        LegacyKeystoreChannel.register(flutterEngine, this)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(
            flutterEngine,
            "memoria_native_ad",
        )
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
