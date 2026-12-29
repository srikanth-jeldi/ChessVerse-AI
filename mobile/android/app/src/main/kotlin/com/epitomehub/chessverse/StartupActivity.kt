package com.epitomehub.chessverse

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterShellArgs
import java.io.File
import java.util.concurrent.Executors

/** A repair UI must not depend on the Flutter library it is trying to recover. */
class StartupActivity : Activity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val handler = Handler(Looper.getMainLooper())
    private var generation = 0
    private var checking = false
    private var startupResolved = false
    private val timeout = Runnable {
        if (checking) {
            generation++
            checking = false
            startupResolved = true
            showRepair("Checking the installation took too long. Please try again.")
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Keep the branded Android splash visible while the native preflight
        // runs. Healthy installs move straight into Flutter; only a damaged
        // install ever replaces this with the repair UI.
        // Never suppress the first drawable window for the full installation or engine timeout.
        val drawDeadline = SystemClock.uptimeMillis() + 400L
        installSplashScreen().setKeepOnScreenCondition {
            !startupResolved && SystemClock.uptimeMillis() < drawDeadline
        }
        super.onCreate(savedInstanceState)
        window.setBackgroundDrawableResource(R.drawable.launch_background)
        checkInstallation()
    }

    private fun checkInstallation() {
        if (checking || worker.isShutdown) return
        checking = true
        startupResolved = false
        val attempt = ++generation
        val info = applicationInfo
        handler.postDelayed(timeout, 8000)
        worker.execute {
            val ready = NativeLibraryInventory.complete(info.nativeLibraryDir,
                info.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0)
            handler.post {
                if (isFinishing || isDestroyed || attempt != generation) return@post
                handler.removeCallbacks(timeout)
                if (ready) {
                    // Keep notification payloads, but never accept renderer/engine overrides
                    // from an exported launcher intent.
                    val next = Intent(this, MainActivity::class.java)
                    // Local notifications launch this activity. The plugin
                    // checks the intent action as well as the payload.
                    when (intent.action) {
                        "SELECT_NOTIFICATION", "SELECT_FOREGROUND_NOTIFICATION" ->
                            next.action = intent.action
                    }
                    intent.extras?.let { next.putExtras(it) }
                    for (key in listOf("enable-software-rendering", "enable-impeller", "dart-flags")) {
                        next.removeExtra(key)
                    }
                    // Keep renderer selection internal and specific to the Galaxy F41.
                    if (android.os.Build.MODEL == "SM-F415F") {
                        next.putExtra("enable-impeller", false)
                    }
                    next.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    // Wait for native library loading without blocking input in FlutterActivity.
                    // Only initialise after the split-install check and use trusted flags.
                    val loader = FlutterInjector.instance().flutterLoader()
                    val launch = Runnable {
                        if (isFinishing || isDestroyed || generation != attempt) return@Runnable
                        checking = false
                        handler.removeCallbacks(timeout)
                        startupResolved = true
                        startActivity(next)
                        finish()
                    }
                    if (loader.initialized()) {
                        launch.run()
                    } else {
                        handler.postDelayed(timeout, 15000)
                        val flags = Intent()
                        if (android.os.Build.MODEL == "SM-F415F") flags.putExtra("enable-impeller", false)
                        loader.startInitialization(applicationContext)
                        loader.ensureInitializationCompleteAsync(
                            applicationContext, FlutterShellArgs.fromIntent(flags).toArray(), handler, launch
                        )
                    }
                } else {
                    checking = false
                    startupResolved = true
                    showRepair("Some essential app files are missing or unreadable. Update ChessVerseAI from Google Play, then try again. Your saved data has not been deleted.")
                }
            }
        }
    }

    private fun showContent(title: String, message: String): LinearLayout {
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
            val pad = (24 * resources.displayMetrics.density).toInt()
            setPadding(pad, pad, pad, pad)
            setBackgroundColor(Color.rgb(6, 23, 35))
        }
        for ((text, size) in listOf(title to 25f, message to 17f)) {
            content.addView(TextView(this).apply {
                this.text = text
                textSize = size
                setTextColor(Color.WHITE)
                setPadding(0, 16, 0, 24)
            })
        }
        setContentView(ScrollView(this).apply { isFillViewport = true; addView(content) })
        return content
    }

    private fun showRepair(message: String) {
        val content = showContent("Repair ChessVerseAI", message)
        content.addView(Button(this).apply {
            text = "Open Google Play"
            setOnClickListener {
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=com.epitomehub.chessverse")))
                } catch (_: ActivityNotFoundException) {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=com.epitomehub.chessverse")))
                    } catch (_: ActivityNotFoundException) {
                        showRepair("Open Google Play and search for ChessVerseAI to update the app.")
                    }
                }
            }
        })
        content.addView(Button(this).apply { text = "Try again"; setOnClickListener { checkInstallation() } })
    }

    override fun onDestroy() {
        generation++
        handler.removeCallbacksAndMessages(null)
        worker.shutdownNow()
        super.onDestroy()
    }
}

internal object NativeLibraryInventory {
    fun complete(nativeDirectory: String?, debug: Boolean): Boolean {
        // libapp is required by AOT releases; debug builds use the kernel asset.
        val required = if (debug) listOf("libflutter.so") else listOf("libflutter.so", "libapp.so")
        if (nativeDirectory == null) return false
        if (required.all { name ->
                File(nativeDirectory, name).let { it.isFile && it.canRead() && it.length() > 0 }
            }) return true
        // Flutter/ReLinker must load from the installed nativeLibraryDir. An
        // APK entry alone is insufficient on OEM builds where extraction or
        // package splits are broken, and previously let damaged installs pass
        // the preflight only to crash in FlutterLoader immediately afterward.
        return false
    }
}
