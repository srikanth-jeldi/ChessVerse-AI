package com.epitomehub.chessverse

import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.webkit.WebView
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewStartUpConfig
import java.util.concurrent.Executor
import java.util.concurrent.atomic.AtomicBoolean
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    private val ttsSettingsChannel = "com.epitomehub.chessverse/tts_settings"
    @Volatile private var selectedRenderMode = "unknown"

    override fun getRenderMode(): RenderMode {
        // Internal A/B experiment only. Production must not switch rendering
        // based on an unverified vendor-driver workaround or external intent.
        if (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE != 0) {
            val candidate = when (intent.getStringExtra("chessverse.test.render_mode")) {
                "surface" -> RenderMode.surface
                "texture" -> RenderMode.texture
                else -> null
            }
            if (candidate != null) {
                selectedRenderMode = candidate.name
                android.util.Log.i("ChessVerseRenderer", "Internal renderer experiment: ${candidate.name}")
                return candidate
            }
        }
        // ColorOS 12 can block the UI thread while FlutterSurfaceView attaches
        // its SurfaceHolder, producing an ANR in FlutterJNI.nativeSurfaceCreated.
        // The same driver-level stall has been observed on Itel Android 14
        // devices. Keep Flutter's faster default everywhere else and use a
        // TextureView only for the affected OEM / OS combinations.
        val isOppoAndroid12 =
            Build.VERSION.SDK_INT in Build.VERSION_CODES.S..Build.VERSION_CODES.S_V2 &&
                (Build.MANUFACTURER.equals("OPPO", ignoreCase = true) ||
                    Build.BRAND.equals("OPPO", ignoreCase = true))
        val isItelAndroid14 =
            Build.VERSION.SDK_INT == Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
                (Build.MANUFACTURER.equals("ITEL", ignoreCase = true) ||
                    Build.BRAND.equals("ITEL", ignoreCase = true))
        // Crashlytics also captures nativeSurfaceCreated lock contention on
        // X6531B / Android 14. Limit this mitigation to the observed model;
        // physical-device verification is still required.
        val isInfinixX6531BAndroid14 =
            Build.VERSION.SDK_INT == Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
                Build.MODEL.equals("Infinix X6531B", ignoreCase = true)
        val isXiaomiAndroid16OrNewer =
            Build.VERSION.SDK_INT >= 36 &&
                (Build.MANUFACTURER.equals("XIAOMI", ignoreCase = true) ||
                    Build.BRAND.equals("XIAOMI", ignoreCase = true) ||
                    Build.BRAND.equals("REDMI", ignoreCase = true) ||
                    Build.BRAND.equals("POCO", ignoreCase = true))

        val mode = if (isOppoAndroid12 || isItelAndroid14 ||
            isInfinixX6531BAndroid14 || isXiaomiAndroid16OrNewer) {
            RenderMode.texture
        } else {
            super.getRenderMode()
        }
        selectedRenderMode = mode.name
        return mode
    }

    // Called only on the ad-environment background queue, after suppression
    // checks. Do not race MobileAds.initialize against provider class loading.
    @androidx.annotation.OptIn(WebViewCompat.ExperimentalAsyncStartUp::class)
    private fun prepareAdWebView(result: MethodChannel.Result) {
        val completed = AtomicBoolean()
        fun finish() {
            if (completed.compareAndSet(false, true)) result.success(false)
        }
        // A missing/disabled provider must not crash the worker. Dart bounds
        // the wait and checks foreground state again before starting ads.
        val executor = Executor { task ->
            java.util.concurrent.ForkJoinPool.commonPool().execute {
                try {
                    task.run()
                } catch (_: RuntimeException) {
                    finish()
                } catch (_: LinkageError) {
                    finish()
                }
            }
        }
        try {
            val config = WebViewStartUpConfig.Builder(executor)
                // Let the provider schedule UI steps asynchronously as well.
                // Otherwise the first ad forces synchronous Chromium startup.
                .setShouldRunUiThreadStartUpTasks(true).build()
            WebViewCompat.startUpWebView(applicationContext, config) { finish() }
        } catch (_: RuntimeException) {
            finish()
        } catch (_: LinkageError) {
            finish()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Suppress ad traffic in automated testing, without changing gameplay.
        // Firebase documents this flag for Test Lab and Play pre-launch tests.
        // Settings reads can cross a Binder/content-provider boundary. Dart's
        // timeout cannot unblock Android's UI thread, so run this non-UI check
        // on Flutter's managed background queue. Ad SDK/UI calls stay on their
        // plugin's normal thread.
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        PlayUpdateChannel.register(applicationContext, messenger)
        val resolver = applicationContext.contentResolver
        MethodChannel(
            messenger,
            "com.epitomehub.chessverse/runtime_diagnostics",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).setMethodCallHandler { call, result ->
            if (call.method == "sdkInt") {
                // No Binder, storage or WebView provider lookup is needed for
                // the startup window policy.
                result.success(Build.VERSION.SDK_INT)
                return@setMethodCallHandler
            }
            if (call.method != "read") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            // This API queries the provider without loading WebView. Keep
            // package-manager/Binder work off the UI thread and separate from
            // the ad environment queue so diagnostics cannot hold up ads.
            val values = mutableMapOf(
                "android_render_mode" to selectedRenderMode,
                "android_api" to Build.VERSION.SDK_INT.toString(),
                // Device capability is not process architecture: some 64-bit
                // chipsets run 32-bit Android/apps. GPU incidents must be
                // compared against the engine actually loaded by the process.
                "android_process_bitness" to if (android.os.Process.is64Bit()) "64" else "32",
                // Public hardware identifiers only (never serial/Android ID).
                // Needed to distinguish PowerVR EGL cohorts without creating
                // a GL context or querying hidden system-property APIs.
                "android_hardware" to Build.HARDWARE,
                "android_board" to Build.BOARD,
                "android_device" to Build.DEVICE
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                try {
                    val provider = WebView.getCurrentWebViewPackage()
                    values["webview_provider"] = provider?.packageName ?: "none"
                    values["webview_version"] = provider?.versionName ?: "unknown"
                } catch (_: Exception) {
                    values["webview_provider"] = "unavailable"
                }
            } else {
                values["webview_provider"] = "unsupported_api"
            }
            result.success(values)
        }
        MethodChannel(
            messenger,
            "com.epitomehub.chessverse/ad_environment",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        )
            .setMethodCallHandler { call, result ->
                if (call.method != "suppressAds") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val testLab = Settings.System.getString(resolver, "firebase.test.lab") == "true"
                    val emulator = Build.HARDWARE == "goldfish" ||
                        Build.HARDWARE == "ranchu" ||
                        Build.PRODUCT.startsWith("sdk_gphone") ||
                        Build.PRODUCT.startsWith("sdk_google_phone")
                    if (testLab || emulator) {
                        result.success(true)
                    } else {
                        prepareAdWebView(result)
                    }
                } catch (_: Exception) {
                    result.error("AD_ENVIRONMENT_UNAVAILABLE", "Unable to check ad test environment", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ttsSettingsChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "installVoiceData") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                openTtsVoiceInstaller()
                result.success(null)
            }
    }

    private fun openTtsVoiceInstaller() {
        try {
            startActivity(Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA))
        } catch (_: ActivityNotFoundException) {
            try {
                startActivity(Intent("com.android.settings.TTS_SETTINGS"))
            } catch (_: ActivityNotFoundException) {
                startActivity(Intent(Settings.ACTION_SETTINGS))
            }
        }
    }
}
