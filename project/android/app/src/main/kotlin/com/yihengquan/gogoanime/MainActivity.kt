package com.yihengquan.gogoanime

import android.content.Intent
import android.hardware.input.InputManager
import android.os.Handler
import android.view.KeyEvent
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.flame_engine.gamepads_android.GamepadsCompatibleActivity

class MainActivity : FlutterActivity(), GamepadsCompatibleActivity {

    private var keyListener: ((KeyEvent) -> Boolean)? = null
    private var motionListener: ((MotionEvent) -> Boolean)? = null

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (keyListener?.invoke(event) == true) return true
        return super.dispatchKeyEvent(event)
    }

    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
        if (motionListener?.invoke(event) == true) return true
        return super.dispatchGenericMotionEvent(event)
    }

    override fun registerInputDeviceListener(
        listener: InputManager.InputDeviceListener,
        handler: Handler?
    ) {
        val inputManager = getSystemService(INPUT_SERVICE) as InputManager
        inputManager.registerInputDeviceListener(listener, handler)
    }

    override fun registerKeyEventHandler(handler: (KeyEvent) -> Boolean) {
        keyListener = handler
    }

    override fun registerMotionEventHandler(handler: (MotionEvent) -> Boolean) {
        motionListener = handler
    }

    private val nativeChannel = "com.yihengquan.gogoanime"
    private val webRequestCode = 1111
    private var methodResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Bridge used to run the Cloudflare challenge in a real WebView and
        // hand the resulting cookie back to Flutter.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, nativeChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCookie" -> {
                        methodResult = result
                        val link = call.argument<String>("link")
                        val dark = call.argument<Boolean>("dark") ?: false
                        if (link == null) {
                            result.error("invalid_link", "A link is required", null)
                        } else {
                            bypassBrowserCheck(link, dark)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (resultCode == webRequestCode) {
            val cookie = data?.getStringExtra("cookie")
            val agent = data?.getStringExtra("agent")
            methodResult?.success(listOf(cookie, agent))
        }
    }

    private fun bypassBrowserCheck(link: String, dark: Boolean) {
        val webIntent = Intent(this, WebActivity::class.java)
        webIntent.putExtra("link", link)
        webIntent.putExtra("dark", dark)
        startActivityForResult(webIntent, webRequestCode)
    }
}
