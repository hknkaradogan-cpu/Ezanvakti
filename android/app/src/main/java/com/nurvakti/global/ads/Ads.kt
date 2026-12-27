package com.nurvakti.global.ads

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.media.AudioManager
import android.os.SystemClock
import android.util.Log
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdListener
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.RequestConfiguration
import com.google.android.gms.ads.interstitial.InterstitialAd
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import com.nurvakti.global.BuildConfig
import kotlinx.coroutines.flow.MutableStateFlow
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Google AdMob: altta sabit banner + doğal geçişlerde (içerik ekranından çıkarken) geçiş reklamı.
 * Kurallar: ezan çalarken, Kur'an/ses çalarken, uygulamanın ilk 60 saniyesinde ve son geçiş reklamından
 * sonraki 3 dakika içinde geçiş reklamı gösterilmez; içerik ekranından her 3 çıkışta en fazla bir kez.
 * Kur'an ekranlarında banner da geçiş reklamı da yoktur (Root.kt, QURAN_ROUTES).
 * Avrupa/İngiltere kullanıcılarına Google'ın onay (UMP) formu otomatik gösterilir.
 */
object Ads {
    private const val TAG = "NurAds"
    private const val MIN_GAP_MS = 3 * 60_000L
    private const val WARMUP_MS = 60_000L
    private const val EVERY_N = 3

    val ready = MutableStateFlow(false)
    val privacyRequired = MutableStateFlow(false)
    private val started = AtomicBoolean(false)
    private val sdkInit = AtomicBoolean(false)
    private var inter: InterstitialAd? = null
    private var loading = false
    private var lastShown = 0L
    private val sessionStart = SystemClock.elapsedRealtime()
    private var transitions = 0

    /** Yalnızca CI: mağaza ekran görüntülerinde test reklamı görünmesin diye. */
    fun disabled(ctx: Context) = BuildConfig.DEBUG && ctx.getSharedPreferences("ci", 0).getBoolean("noads", false)

    fun start(act: Activity) {
        if (!BuildConfig.ADS_ENABLED || disabled(act) || !started.compareAndSet(false, true)) return
        val ci = UserMessagingPlatform.getConsentInformation(act)
        ci.requestConsentInfoUpdate(act, ConsentRequestParameters.Builder().build(), {
            UserMessagingPlatform.loadAndShowConsentFormIfRequired(act) { err ->
                if (err != null) Log.w(TAG, "consent form: ${err.message}")
                privacyRequired.value = ci.privacyOptionsRequirementStatus == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
                if (ci.canRequestAds()) initSdk(act)
            }
        }, { err -> Log.w(TAG, "consent update: ${err.message}"); if (ci.canRequestAds()) initSdk(act) })
        // Önceki oturumda verilen onay hemen kullanılabilir; ağ yanıtını beklemeye gerek yok.
        if (ci.canRequestAds()) initSdk(act)
    }

    /** Onay formunun gösterilmediği ülkelerde (ör. Türkiye) açık rıza alınmadığı için yalnızca kişiselleştirilmemiş reklam istenir. */
    fun request(ctx: Context): AdRequest {
        val asked = UserMessagingPlatform.getConsentInformation(ctx).consentStatus == ConsentInformation.ConsentStatus.OBTAINED
        val b = AdRequest.Builder()
        if (!asked) b.addNetworkExtrasBundle(com.google.ads.mediation.admob.AdMobAdapter::class.java, android.os.Bundle().apply { putString("npa", "1") })
        return b.build()
    }

    fun showPrivacyOptions(act: Activity) = UserMessagingPlatform.showPrivacyOptionsForm(act) { err -> if (err != null) Log.w(TAG, "privacy form: ${err.message}") }

    private fun initSdk(act: Activity) {
        if (!sdkInit.compareAndSet(false, true)) return
        MobileAds.setRequestConfiguration(RequestConfiguration.Builder()
            .setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_G).build())
        val app = act.applicationContext
        Thread {
            MobileAds.initialize(app) {
                Log.i(TAG, "sdk ready")
                android.os.Handler(android.os.Looper.getMainLooper()).post { ready.value = true; loadInter(app) }
            }
        }.start()
    }

    private fun loadInter(ctx: Context) {
        if (inter != null || loading) return
        // Gerçek geçiş reklamı birimi verilmediyse yayın sürümünde Google test reklamı gösterme.
        if (!BuildConfig.DEBUG && BuildConfig.ADMOB_INTERSTITIAL.startsWith("ca-app-pub-3940256099942544")) return
        loading = true
        InterstitialAd.load(ctx, BuildConfig.ADMOB_INTERSTITIAL, Ads.request(ctx), object : InterstitialAdLoadCallback() {
            override fun onAdLoaded(ad: InterstitialAd) { loading = false; inter = ad; Log.i(TAG, "interstitial loaded") }
            override fun onAdFailedToLoad(e: LoadAdError) { loading = false; inter = null; Log.w(TAG, "interstitial failed code=${e.code} ${e.message}") }
        })
    }

    /** Kullanıcı bir içerik ekranından geri döndüğünde çağrılır. */
    fun onContentExit(act: Activity) {
        transitions++
        if (transitions % EVERY_N != 0) return
        maybeShow(act, force = false)
    }

    fun maybeShow(act: Activity, force: Boolean) {
        if (disabled(act) || !ready.value || com.nurvakti.global.alarm.AdhanService.active) return
        val ad = inter ?: run { loadInter(act.applicationContext); return }
        val now = SystemClock.elapsedRealtime()
        if (!force) {
            if (now - sessionStart < WARMUP_MS || (lastShown != 0L && now - lastShown < MIN_GAP_MS)) return
            if (act.getSystemService(AudioManager::class.java).isMusicActive) return
        }
        ad.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdShowedFullScreenContent() { Log.i(TAG, "interstitial shown") }
            override fun onAdDismissedFullScreenContent() { inter = null; loadInter(act.applicationContext) }
            override fun onAdFailedToShowFullScreenContent(e: AdError) { inter = null; Log.w(TAG, "interstitial show failed ${e.message}"); loadInter(act.applicationContext) }
        }
        lastShown = now
        ad.show(act)
    }
}

fun Context.findActivity(): Activity? { var c: Context? = this; while (c is ContextWrapper) { if (c is Activity) return c; c = c.baseContext }; return null }

/** Ekranın altında, genişliğe uyan sabit (anchored adaptive) banner. */
@Composable fun AdBanner(modifier: Modifier = Modifier) {
    val ctx = LocalContext.current
    val ready by Ads.ready.collectAsState()
    if (!ready || Ads.disabled(ctx)) return
    val widthDp = LocalConfiguration.current.screenWidthDp
    val view = remember(widthDp) {
        AdView(ctx).apply {
            adUnitId = BuildConfig.ADMOB_BANNER
            setAdSize(AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(ctx, widthDp))
            adListener = object : AdListener() {
                override fun onAdLoaded() { Log.i("NurAds", "banner loaded") }
                override fun onAdFailedToLoad(e: LoadAdError) { Log.w("NurAds", "banner failed code=${e.code} ${e.message}") }
            }
            loadAd(Ads.request(ctx))
        }
    }
    DisposableEffect(view) { onDispose { view.destroy() } }
    val h = view.adSize?.height ?: 50
    AndroidView({ view }, modifier.fillMaxWidth().height(h.dp))
}
