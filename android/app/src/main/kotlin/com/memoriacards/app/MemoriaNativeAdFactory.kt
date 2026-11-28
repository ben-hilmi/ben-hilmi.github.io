package com.memoriacards.app

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.plugins.googlemobileads.NativeAdFactory

/**
 * Vite `NativeAdContentLayout` / `FullAdCardLayout` karşılığı.
 *
 * XML şablonu yerine programatik View'lar kullanılır; böylece tema renkleri
 * ve 7 dildeki metinler `customOptions` üzerinden doğrudan aktarılır.
 */
class MemoriaNativeAdFactory(private val context: Context) : NativeAdFactory {

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?,
    ): NativeAdView {
        val options = customOptions ?: emptyMap()
        // A25 — customOptions her zaman Flutter temasından gelir; eksik kalırsa
        // sabit açık tema yerine cihazın kendi tema attr'larına düşülür.
        val background = color(
            options["background"],
            themeColor(android.R.attr.colorBackground, Color.WHITE),
        )
        val surface = color(options["surface"], background)
        val textPrimary = color(
            options["textPrimary"],
            themeColor(android.R.attr.textColorPrimary, Color.parseColor("#20242B")),
        )
        val textSecondary = color(
            options["textSecondary"],
            themeColor(android.R.attr.textColorSecondary, Color.parseColor("#777E8C")),
        )
        val accent = color(
            options["accent"],
            themeColor(android.R.attr.colorAccent, Color.parseColor("#5B7C6B")),
        )
        val accentSoft = color(options["accentSoft"], surface)
        val border = color(
            options["border"],
            themeColor(android.R.attr.colorControlNormal, Color.parseColor("#E4E8E4")),
        )
        // Yedek metinler de yerel kaynaktan gelir; Türkçe sabit yok.
        val sponsored = string(
            options["sponsored"],
            context.getString(R.string.memoria_ad_sponsored),
        )
        val dismissLabel = string(
            options["dismissLabel"],
            context.getString(R.string.memoria_ad_close),
        )
        val badgeTextSp = sp(options["badgeTextSp"], 11f)
        val advertiserTextSp = sp(options["advertiserTextSp"], 11f)
        val dismissTextSp = sp(options["dismissTextSp"], 11f)

        val adView = NativeAdView(context).apply {
            setBackgroundColor(surface)
            val rounded = GradientDrawable().apply {
                setColor(surface)
                cornerRadius = dp(20).toFloat()
                setStroke(1, border)
            }
            setBackground(rounded)
            clipToOutline = true
        }

        val content = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.MATCH_PARENT,
            )
            setPadding(dp(16), dp(12), dp(16), dp(14))
        }

        val top = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
        }
        val badge = TextView(context).apply {
            text = sponsored
            textSize = badgeTextSp
            setTextColor(textSecondary)
            typeface = Typeface.DEFAULT_BOLD
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
        }
        val advertiser = TextView(context).apply {
            textSize = advertiserTextSp
            setTextColor(textSecondary)
            maxLines = 1
            layoutParams = LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                1f,
            ).apply { setMargins(dp(8), 0, dp(8), 0) }
        }
        val dismiss = TextView(context).apply {
            text = dismissLabel
            textSize = dismissTextSp
            setTextColor(onColor(accentSoft))
            setBackground(GradientDrawable().apply {
                setColor(accentSoft)
                cornerRadius = dp(10).toFloat()
            })
            setPadding(dp(8), dp(3), dp(8), dp(3))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
        }
        top.addView(badge)
        top.addView(advertiser)
        top.addView(dismiss)
        content.addView(top)

        val media = MediaView(context).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            ).apply { setMargins(0, dp(10), 0, dp(10)) }
            setBackgroundColor(background)
            clipToOutline = true
        }
        content.addView(media)

        val headline = TextView(context).apply {
            textSize = 18f
            setTextColor(textPrimary)
            typeface = Typeface.DEFAULT_BOLD
            maxLines = 2
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
        }
        content.addView(headline)

        val body = TextView(context).apply {
            textSize = 13.5f
            setTextColor(textSecondary)
            maxLines = 2
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { setMargins(0, dp(4), 0, 0) }
        }
        content.addView(body)

        val icon = ImageView(context).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            visibility = View.GONE
            layoutParams = LinearLayout.LayoutParams(dp(30), dp(30)).apply {
                setMargins(0, dp(6), dp(8), 0)
            }
        }
        val cta = Button(context).apply {
            textSize = 13f
            setTextColor(onColor(accent))
            setBackground(GradientDrawable().apply {
                setColor(accent)
                cornerRadius = dp(12).toFloat()
            })
            isAllCaps = false
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { setMargins(0, dp(10), 0, 0) }
        }
        val bottom = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
        }
        bottom.addView(icon)
        bottom.addView(cta)
        content.addView(bottom)

        adView.addView(content)

        adView.headlineView = headline
        adView.bodyView = body
        adView.mediaView = media
        adView.callToActionView = cta
        adView.advertiserView = advertiser
        adView.iconView = icon

        headline.text = nativeAd.headline ?: ""
        media.setMediaContent(nativeAd.mediaContent)

        if (nativeAd.body.isNullOrBlank()) {
            body.visibility = View.GONE
        } else {
            body.text = nativeAd.body
        }
        if (nativeAd.callToAction.isNullOrBlank()) {
            cta.visibility = View.GONE
        } else {
            cta.text = nativeAd.callToAction
        }
        if (nativeAd.advertiser.isNullOrBlank()) {
            advertiser.visibility = View.GONE
        } else {
            advertiser.text = nativeAd.advertiser
        }
        val iconDrawable = nativeAd.icon?.drawable
        if (iconDrawable == null) {
            icon.visibility = View.GONE
        } else {
            icon.setImageDrawable(iconDrawable)
            icon.visibility = View.VISIBLE
        }

        adView.setNativeAd(nativeAd)
        return adView
    }

    private fun color(value: Any?, fallback: Int): Int = when (value) {
        is Number -> value.toInt()
        is String -> runCatching { Color.parseColor(value) }.getOrDefault(fallback)
        else -> fallback
    }

    private fun string(value: Any?, fallback: String): String =
        value as? String ?: fallback

    private fun themeColor(attr: Int, fallback: Int): Int {
        val typed = TypedValue()
        if (!context.theme.resolveAttribute(attr, typed, true)) return fallback
        // attr doğrudan renk ya da color state list kaynağı olabilir.
        return if (typed.resourceId != 0) {
            try {
                context.getColor(typed.resourceId)
            } catch (_: Exception) {
                fallback
            }
        } else {
            typed.data
        }
    }

    private fun sp(value: Any?, fallback: Float): Float = when (value) {
        is Number -> value.toFloat().coerceIn(9f, 24f)
        else -> fallback
    }

    /// Yazı rengini zemin parlaklığından seçer; açık/koyu temada okunur kalır.
    private fun onColor(background: Int): Int {
        val luminance = 0.2126 * Color.red(background) / 255.0 +
            0.7152 * Color.green(background) / 255.0 +
            0.0722 * Color.blue(background) / 255.0
        return if (luminance > 0.55) Color.parseColor("#20242B") else Color.WHITE
    }

    private fun dp(value: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP,
        value.toFloat(),
        context.resources.displayMetrics,
    ).toInt()
}
