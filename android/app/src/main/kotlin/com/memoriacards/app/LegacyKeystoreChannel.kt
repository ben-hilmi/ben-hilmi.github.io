package com.memoriacards.app

import android.content.Context
import android.util.Base64
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.nio.charset.StandardCharsets
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec

/**
 * PRD v3 §8 — v120 Capacitor `SecureJournalPlugin` ile aynı Android Keystore
 * alias'ını kullanır. Eski `provider: "android"` gün kayıtları yalnızca bu
 * köprüyle açılabilir; WebView/JS tarafındaki `browser_key` ile açılamaz.
 *
 * Anahtar dışarı çıkarılmaz (extractable değildir); yalnızca decrypt yapılır.
 */
object LegacyKeystoreChannel {
    const val CHANNEL = "com.memoriacards.app/legacy_keystore"
    private const val ALIAS = "memoria_journal_v2"
    private const val METHOD_DECRYPT = "decrypt"
    private const val METHOD_HAS_WEBVIEW_DATA = "hasLegacyWebViewData"

    fun register(engine: FlutterEngine, context: Context) {
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, CHANNEL, StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result -> handle(call, result, context) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result, context: Context) {
        when (call.method) {
            METHOD_HAS_WEBVIEW_DATA -> hasLegacyWebViewData(context, result)
            METHOD_DECRYPT -> decrypt(call, result)
            else -> result.notImplemented()
        }
    }

    /**
     * WebView hiç oluşturulmadan ÖNCE çağrılır. Eski Capacitor uygulamasının
     * IndexedDB/Local Storage dizinleri varsa "eski veri var" kabul edilir;
     * WebView export'u boş döndürse bile migrasyon bayrağı yazılmaz. Böylece
     * erişim hatası sessiz veri kaybına dönüşmez.
     *
     * WebView oluşturulduktan sonra bu dizinler oluşturulabileceğinden kontrol
     * mutlaka export'tan önce yapılmalıdır.
     */
    private fun hasLegacyWebViewData(context: Context, result: MethodChannel.Result) {
        try {
            // applicationInfo.dataDir API 1+; context.dataDir API 24+ would
            // break minSdk 23 devices.
            val base = File(context.applicationInfo.dataDir, "app_webview")
            val candidates = listOf(
                File(base, "Default/IndexedDB"),
                File(base, "IndexedDB"),
                File(base, "Default/Local Storage"),
                File(base, "Local Storage"),
            )
            result.success(candidates.any { path -> path.exists() })
        } catch (error: Exception) {
            // Şüphe durumunda "veri var" de; bayrak yazılmasın.
            result.success(true)
        }
    }

    private fun decrypt(call: MethodCall, result: MethodChannel.Result) {
        try {
            val dateKey = call.argument<String>("dateKey")
                ?: throw IllegalArgumentException("dateKey is missing")
            val iv = call.argument<String>("iv")
                ?: throw IllegalArgumentException("iv is missing")
            val data = call.argument<String>("data")
                ?: throw IllegalArgumentException("data is missing")

            val store = KeyStore.getInstance("AndroidKeyStore")
            store.load(null)
            if (!store.containsAlias(ALIAS)) {
                throw IllegalStateException("Legacy journal key is unavailable")
            }

            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(
                Cipher.DECRYPT_MODE,
                store.getKey(ALIAS, null),
                GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP)),
            )
            cipher.updateAAD(dateKey.toByteArray(StandardCharsets.UTF_8))
            val plain = cipher.doFinal(Base64.decode(data, Base64.NO_WRAP))
            result.success(String(plain, StandardCharsets.UTF_8))
        } catch (error: Exception) {
            // Hata durumunda veri değiştirilmez; Dart tarafı migrasyon
            // bayrağını yazmaz ve kullanıcıya yedek içe aktarma yolunu sunar.
            result.error("LEGACY_DECRYPT_FAILED", error.message, null)
        }
    }
}
