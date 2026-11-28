package com.memoriacards.app

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.media.*
import android.os.*
import android.provider.MediaStore
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.appcompat.app.AppCompatDelegate
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.os.LocaleListCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.security.KeyStore
import java.util.Calendar
import java.util.Locale
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import kotlin.math.*

class MemoriaServices(private val activity: MainActivity, engine: FlutterEngine) {
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var permissionResult: MethodChannel.Result? = null
    private var documentResult: MethodChannel.Result? = null
    private var documentBytes: ByteArray? = null
    private var launch: Map<String, String>? = navigation(activity.intent)
    private var detached = false
    init {
        // Kanallar ilk bildirimden önce oluşur; kullanıcı önem seviyesini
        // ayarlardan önceden değiştirebilir.
        MemoriaReminders.createChannels(activity.applicationContext)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "sound.play" -> { MemoriaSound.play(activity.applicationContext, call.argument<String>("kind") ?: "swipe"); result.success(null) }
                "notifications.permission" -> result.success(mapOf("granted" to granted(activity)))
                "notifications.requestPermission" -> {
                    val force = call.argument<Boolean>("force") ?: false
                    val prefs = activity.getSharedPreferences("memoria_native_reminders", Context.MODE_PRIVATE)
                    val asked = prefs.getBoolean("post_notifications_asked", false)
                    val showRationale = Build.VERSION.SDK_INT >= 33 && activity.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)
                    when {
                        granted(activity) -> result.success(mapOf("granted" to true, "prompted" to false))
                        Build.VERSION.SDK_INT < 33 -> result.success(mapOf("granted" to false, "prompted" to false))
                        permissionResult != null -> result.error("PERMISSION_BUSY", null, null)
                        !force && showRationale -> result.success(mapOf("granted" to false, "prompted" to false, "rationale" to true))
                        !force && asked && !showRationale -> result.success(mapOf("granted" to false, "prompted" to false, "permanentlyDenied" to true))
                        else -> {
                            prefs.edit().putBoolean("post_notifications_asked", true).apply()
                            permissionResult = result
                            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST)
                        }
                    }
                }
                "notifications.openSettings" -> {
                    try {
                        val intent = Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, activity.packageName)
                        activity.startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) { result.error("SETTINGS_UNAVAILABLE", null, null) }
                }
                "locale.set" -> {
                    val code = (call.argument<String>("language") ?: "en").ifBlank { "en" }
                    try {
                        if (AppCompatDelegate.getApplicationLocales().toLanguageTags() != code) {
                            AppCompatDelegate.setApplicationLocales(
                                LocaleListCompat.create(Locale.forLanguageTag(code)),
                            )
                        }
                        result.success(null)
                    } catch (_: Exception) { result.error("LOCALE_UNAVAILABLE", null, null) }
                }
                "notifications.configure" -> background(result) {
                    MemoriaReminders.configure(activity.applicationContext, call.argument<String>("plan") ?: "[]", call.argument<Boolean>("redact") ?: true); null
                }
                "notifications.privacy" -> background(result) { MemoriaReminders.privacy(activity.applicationContext, call.argument<Boolean>("redact") ?: true); null }
                "notifications.launch" -> { result.success(launch); launch = null }
                "document.savePdf" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val name = (call.argument<String>("name") ?: "memoria.pdf").replace(Regex("[^a-zA-Z0-9_.-]"), "_").take(150)
                    if (bytes == null || bytes.isEmpty()) result.error("PDF_EMPTY", null, null)
                    else if (Build.VERSION.SDK_INT >= 29) background(result) { saveDownloads(bytes, name); true }
                    else if (documentResult != null) result.error("DOCUMENT_BUSY", null, null)
                    else {
                        documentBytes = bytes; documentResult = result
                        try { activity.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("application/pdf").putExtra(Intent.EXTRA_TITLE, name), DOCUMENT_REQUEST) }
                        catch (_: Exception) { documentBytes = null; documentResult = null; result.error("DOCUMENT_UNAVAILABLE", null, null) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
    private fun background(result: MethodChannel.Result, task: () -> Any?) {
        worker.execute {
            try { val value = task(); main.post { if (!detached) result.success(value) } }
            catch (_: Exception) { main.post { if (!detached) result.error("LOCAL_OPERATION_FAILED", null, null) } }
        }
    }
    private fun saveDownloads(bytes: ByteArray, name: String) {
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name); put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
            put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Memoria"); put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val resolver = activity.contentResolver
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: throw IllegalStateException()
        try {
            (resolver.openOutputStream(uri) ?: throw IllegalStateException()).use { it.write(bytes); it.flush() }
            resolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        } catch (error: Exception) { resolver.delete(uri, null, null); throw error }
    }
    fun onPermissionResult(requestCode: Int) {
        if (requestCode != PERMISSION_REQUEST) return
        val response = mapOf(
            "granted" to granted(activity),
            "prompted" to true,
            "permanentlyDenied" to (Build.VERSION.SDK_INT >= 33 && !granted(activity) && !activity.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)),
        )
        permissionResult?.success(response); permissionResult = null
    }
    fun onDocumentResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != DOCUMENT_REQUEST) return
        val result = documentResult ?: return
        val bytes = documentBytes; val uri = data?.data
        documentResult = null; documentBytes = null
        if (resultCode != Activity.RESULT_OK || uri == null || bytes == null) { result.success(false); return }
        background(result) { (activity.contentResolver.openOutputStream(uri) ?: throw IllegalStateException()).use { it.write(bytes); it.flush() }; true }
    }
    fun onNewIntent(intent: Intent) {
        val event = navigation(intent) ?: return
        launch = event; channel.invokeMethod("notifications.open", event)
    }
    fun detach() {
        detached = true; channel.setMethodCallHandler(null)
        permissionResult?.error("ACTIVITY_CLOSED", null, null); permissionResult = null
        documentResult?.success(false); documentResult = null; documentBytes = null; worker.shutdown()
    }
    companion object {
        const val CHANNEL = "com.memoriacards.app/platform"
        const val PERMISSION_REQUEST = 8321
        const val DOCUMENT_REQUEST = 8322
        fun granted(context: Context): Boolean = (Build.VERSION.SDK_INT < 33 || ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) && NotificationManagerCompat.from(context).areNotificationsEnabled()
        private fun navigation(intent: Intent?): Map<String, String>? {
            if (intent?.getBooleanExtra("memoria_reminder", false) != true) return null
            val event = mapOf("date" to (intent.getStringExtra("date") ?: ""), "entryId" to (intent.getStringExtra("entryId") ?: ""))
            intent.removeExtra("memoria_reminder"); return event
        }
    }
}

/** Only encrypted notification plans persist. Alarm intents contain IDs only. */
object MemoriaReminders {
    private const val CHANNEL_DAILY = "memoria_daily_reminders"
    private const val CHANNEL_PAST = "memoria_past_reminders"
    private const val PREFS = "memoria_native_reminders"
    private const val KEY = "memoria_reminder_plan_v1"
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (!store.containsAlias(KEY)) KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(KEY, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setKeySize(256).build()); generateKey()
        }
        return store.getKey(KEY, null) as SecretKey
    }
    private fun write(context: Context, plan: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key()); updateAAD(KEY.toByteArray(Charsets.UTF_8)) }
        val sealed = JSONObject().put("iv", Base64.encodeToString(cipher.iv, Base64.NO_WRAP)).put("data", Base64.encodeToString(cipher.doFinal(plan.toByteArray(Charsets.UTF_8)), Base64.NO_WRAP))
        if (!context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("plan", sealed.toString()).commit()) throw IllegalStateException()
    }
    private fun read(context: Context): JSONArray {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("plan", null) ?: return JSONArray()
        val sealed = JSONObject(raw)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, Base64.decode(sealed.getString("iv"), Base64.NO_WRAP))); updateAAD(KEY.toByteArray(Charsets.UTF_8)) }
        return JSONArray(String(cipher.doFinal(Base64.decode(sealed.getString("data"), Base64.NO_WRAP)), Charsets.UTF_8))
    }
    private fun pending(context: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(context, id, Intent(context, MemoriaReminderReceiver::class.java).setAction("com.memoriacards.app.REMINDER").putExtra("id", id), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    @Synchronized fun privacy(context: Context, redact: Boolean) {
        if (!context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean("redact", redact).commit()) throw IllegalStateException()
        if (redact) for (id in 1100..1129) NotificationManagerCompat.from(context).cancel(id)
    }
    /** İki ayrı kanal: kullanıcı günlük ve geçmiş anı önemini bağımsız ayarlar. */
    fun createChannels(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val daily = NotificationChannel(
            CHANNEL_DAILY,
            context.getString(R.string.notification_channel_daily),
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = context.getString(R.string.notification_channel_daily_desc)
            lockscreenVisibility = Notification.VISIBILITY_PRIVATE
        }
        val past = NotificationChannel(
            CHANNEL_PAST,
            context.getString(R.string.notification_channel_past),
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = context.getString(R.string.notification_channel_past_desc)
            lockscreenVisibility = Notification.VISIBILITY_PRIVATE
        }
        manager.createNotificationChannel(daily)
        manager.createNotificationChannel(past)
    }
    @Synchronized fun configure(context: Context, raw: String, redact: Boolean) {
        val next = JSONArray(raw); require(next.length() <= 31)
        for (i in 0 until next.length()) {
            val item = next.getJSONObject(i); val id = item.getInt("id")
            require(id == 1001 || id in 1100..1129)
            require(item.getString("title").length <= 200 && item.getString("body").length <= 500)
            val hour = item.optInt("hour", if (id == 1001) 18 else 11)
            val minute = item.optInt("minute", 0)
            require(hour in 0..23 && minute in 0..59)
        }
        privacy(context, redact); write(context, next.toString())
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarm.cancel(pending(context, 1001)); alarm.cancel(pending(context, 1002))
        for (id in 1100..1129) alarm.cancel(pending(context, id))
        schedule(context, next)
    }
    @Synchronized fun restore(context: Context) { schedule(context, read(context)) }
    private fun schedule(context: Context, plan: JSONArray) {
        if (!MemoriaServices.granted(context)) return
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until plan.length()) {
            val item = plan.getJSONObject(i)
            val daily = item.optBoolean("daily")
            val hour = item.optInt("hour", if (daily) 18 else 11)
            val minute = item.optInt("minute", 0)
            val at = if (daily) nextDaily(hour, minute) else localTime(item.getString("day"), hour, minute)
            if (at > System.currentTimeMillis()) alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending(context, item.getInt("id")))
        }
    }
    private fun nextDaily(hour: Int, minute: Int): Long = Calendar.getInstance().apply {
        set(Calendar.HOUR_OF_DAY, hour); set(Calendar.MINUTE, minute); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
    }.timeInMillis
    private fun localTime(day: String, hour: Int, minute: Int): Long {
        val parts = day.split('-'); require(parts.size == 3)
        return Calendar.getInstance().apply { isLenient = false; set(parts[0].toInt(), parts[1].toInt()-1, parts[2].toInt(), hour, minute, 0); set(Calendar.MILLISECOND, 0) }.timeInMillis
    }
    @Synchronized fun deliver(context: Context, id: Int) {
        val plan = read(context)
        if (!MemoriaServices.granted(context)) return
        val item = (0 until plan.length()).map { plan.getJSONObject(it) }.firstOrNull { it.getInt("id") == id } ?: return
        if (!item.optBoolean("daily")) {
            val scheduled = localTime(item.getString("day"), item.optInt("hour", 11), item.optInt("minute", 0))
            if (scheduled > System.currentTimeMillis() || System.currentTimeMillis() - scheduled > 12 * 60 * 60 * 1000L) return
        }
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        createChannels(context)
        val channelId = if (item.optBoolean("daily")) CHANNEL_DAILY else CHANNEL_PAST
        val isPrivate = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean("redact", true)
        val body = if (isPrivate && !item.optBoolean("daily")) item.getString("privateBody") else item.getString("body")
        val intent = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP).putExtra("memoria_reminder", true).putExtra("date", item.optString("targetDate")).putExtra("entryId", item.optString("entryId"))
        val content = PendingIntent.getActivity(context, id, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val publicVersion = NotificationCompat.Builder(context, channelId).setSmallIcon(R.drawable.ic_stat_memoria).setContentTitle("Memoria").setContentText(item.optString("privateBody", "Memoria")).build()
        val notification = NotificationCompat.Builder(context, channelId).setSmallIcon(R.drawable.ic_stat_memoria).setContentTitle(item.getString("title")).setContentText(body).setStyle(NotificationCompat.BigTextStyle().bigText(body)).setContentIntent(content).setAutoCancel(true).setVisibility(NotificationCompat.VISIBILITY_PRIVATE).setPublicVersion(publicVersion).build()
        manager.notify(id, notification)
        if (item.optBoolean("daily")) (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, nextDaily(item.optInt("hour", 18), item.optInt("minute", 0)), pending(context, id))
    }
}
class MemoriaReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        Thread { try { if (intent.action == "com.memoriacards.app.REMINDER") MemoriaReminders.deliver(context.applicationContext, intent.getIntExtra("id", -1)) else MemoriaReminders.restore(context.applicationContext) } catch (_: Exception) { /* Retry at next app start. */ } finally { pending.finish() } }.start()
    }
}

object MemoriaSound {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private data class Voice(val start: Double, val duration: Double, val from: Double, val to: Double, val gain: Double, val endGain: Double, val triangle: Boolean = false)
    fun play(context: Context, kind: String) {
        if ((context.getSystemService(Context.AUDIO_SERVICE) as AudioManager).ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        worker.execute {
            try {
                val voices = when (kind) {
                    "submit" -> listOf(Voice(0.0, 0.08, 520.0, 880.0, 0.02, 0.0001), Voice(0.04, 0.10, 1040.0, 1320.0, 0.02, 0.0001, true))
                    "dice" -> listOf(0.0, 0.10, 0.22, 0.35).mapIndexed { i, at -> Voice(at, 0.05, if (i == 3) 750.0 else 450.0+i*80, 100.0, 0.015, 0.001) }
                    "year" -> listOf(Voice(0.0, 0.12, 340.0, 70.0, 0.025, 0.001, true), Voice(0.0, 0.12, 560.0, 120.0, 0.025, 0.001))
                    "warp" -> listOf(Voice(0.0, 0.18, 360.0, 820.0, 0.02, 0.0001))
                    else -> listOf(Voice(0.0, 0.06, 650.0, 120.0, 0.015, 0.001))
                }
                val rate = 44100; val duration = voices.maxOf { it.start+it.duration }; val mix = DoubleArray((duration*rate).toInt()+1)
                for (voice in voices) { var phase=0.0; for (sample in 0 until (voice.duration*rate).toInt()) {
                    val fraction=sample/(voice.duration*rate); val frequency=voice.from*(voice.to/voice.from).pow(fraction); phase += 2*PI*frequency/rate
                    val wave=if(voice.triangle) 2.0/PI*asin(sin(phase)) else sin(phase)
                    mix[(voice.start*rate).toInt()+sample] += wave*voice.gain*(voice.endGain/voice.gain).pow(fraction)
                } }
                val pcm=ShortArray(mix.size){(mix[it].coerceIn(-1.0,1.0)*Short.MAX_VALUE).toInt().toShort()}
                val track=AudioTrack.Builder().setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()).setAudioFormat(AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(rate).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build()).setBufferSizeInBytes(pcm.size*2).setTransferMode(AudioTrack.MODE_STATIC).build()
                track.write(pcm,0,pcm.size); track.play()
                main.postDelayed({ try { track.stop() } catch (_: Exception) {} finally { track.release() } },(duration*1000).toLong()+100)
            } catch (_: Exception) { /* Never fail a note operation for audio. */ }
        }
    }
}
