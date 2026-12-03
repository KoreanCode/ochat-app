package com.orangefactory.ochat_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationCompat
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class OchatMessagingService : FirebaseMessagingService() {
    override fun onNewToken(token: String) { Handler(Looper.getMainLooper()).post { MainActivity.pushChannel?.invokeMethod("token", token) } }
    override fun onMessageReceived(message: RemoteMessage) {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel("messages", "채팅 메시지", NotificationManager.IMPORTANCE_HIGH))
        val intent = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        message.data["channelId"]?.let { intent.putExtra("channelId", it) }
        val id = (message.messageId ?: System.currentTimeMillis().toString()).hashCode()
        val pending = PendingIntent.getActivity(this, id, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(this, "messages")
            .setSmallIcon(android.R.drawable.ic_dialog_email)
            .setContentTitle(message.notification?.title ?: message.data["title"] ?: "O’chat")
            .setContentText(message.notification?.body ?: message.data["body"] ?: "새 메시지")
            .setAutoCancel(true).setContentIntent(pending).build()
        try { manager.notify(id, notification) } catch (_: SecurityException) { }
    }
}
