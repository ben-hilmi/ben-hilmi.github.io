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
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin.NativeAdFactory

/**
 * Vite `NativeAdContentLayout` / `FullAdCardLayout` karşılığı.
 *
 * XML şablonu yerine programatik View'lar kullanılır; böylece tema renkleri
 * ve 7 dildeki metinler `customOptions` üzerinden doğrudan aktarılır.
 */
class MemoriaNativeAdFactory(private val context: Context) : NativeAdFactory {

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>,
    ): NativeAdView {
        val options = customOptions
        val background = color(options["background"], Color.WHITE)
        val surface = color(options["surface"], background)
        val textPrimary = color(options["textPrimary"], Color.parseColor("#20242B"))
        val textSecondary = color(options["textSecondary"], Color.parseColor("#777E8C"))
        val accent = color(options["accent"], Color.parseColor("#5B7C6B"))
        val accentSoft = color(options["accentSoft"], surface)
        val border = color(options["border"], Color.parseColor("#E4E8E4"))
        val sponsored = string(options["sponsored"], "Sponsored")
        val dismissLabel = string(options["dismissLabel"], "Kapat")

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
            textSize = 10.5f
            setTextColor(textSecondary)
            typeface = Typeface.DEFAULT_BOLD
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
        }
        val advertiser = TextView(context).apply {
            textSize = 10.5f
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
            textSize = 10.5f
            setTextColor(accent)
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
            setTextColor(Color.WHITE)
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

    private fun dp(value: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP,
        value.toFloat(),
        context.resources.displayMetrics,
    ).toInt()
}
