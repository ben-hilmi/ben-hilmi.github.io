package com.memoriacards.app

import android.os.Bundle
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import android.content.Intent
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin

class MainActivity : FlutterFragmentActivity() {
    private var memoriaServices: MemoriaServices? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Sistem splash'ini Flutter ilk frame'i çizene kadar korur; ardından
        // postSplashScreenTheme ile NormalTheme'e geçilir.
        installSplashScreen()
        super.onCreate(savedInstanceState)
    }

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
        memoriaServices = MemoriaServices(this, flutterEngine)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        memoriaServices?.detach()
        memoriaServices = null
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(
            flutterEngine,
            "memoria_native_ad",
        )
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        memoriaServices?.onNewIntent(intent)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        memoriaServices?.onPermissionResult(requestCode)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        memoriaServices?.onDocumentResult(requestCode, resultCode, data)
    }
}
