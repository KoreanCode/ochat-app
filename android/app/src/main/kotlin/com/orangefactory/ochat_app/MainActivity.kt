package com.orangefactory.ochat_app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object { var pushChannel: MethodChannel? = null }
    private var permissionResult: MethodChannel.Result? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pushChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ochat/push")
        pushChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "register" -> {
                    if (FirebaseApp.getApps(this).isEmpty() && FirebaseApp.initializeApp(this) == null) {
                        result.error("configuration", "Flutter Android 앱의 Firebase 설정이 필요합니다.", null)
                    } else if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        permissionResult = result
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 704)
                    } else { registerToken(); result.success(true) }
                }
                "pending" -> result.success(intent?.getStringExtra("channelId"))
                else -> result.notImplemented()
            }
        }
    }
    private fun registerToken() {
        FirebaseMessaging.getInstance().token.addOnSuccessListener { pushChannel?.invokeMethod("token", it) }
            .addOnFailureListener { pushChannel?.invokeMethod("error", it.localizedMessage) }
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 704) {
            val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
            if (granted) registerToken()
            permissionResult?.success(granted)
            permissionResult = null
        }
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra("channelId")?.let { pushChannel?.invokeMethod("open", mapOf("channelId" to it)) }
    }
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pushChannel?.setMethodCallHandler(null)
        pushChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
