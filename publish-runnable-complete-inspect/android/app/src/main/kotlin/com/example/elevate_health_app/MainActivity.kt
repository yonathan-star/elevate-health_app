package com.example.elevate_health_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

// v2 embedding MainActivity. Creates a notification channel at startup
// and sets its category to ALARM when available so the system shows the
// "Alarms & reminders" settings toggle for your app's channel.
class MainActivity: FlutterActivity() {
	override fun onCreate(savedInstanceState: Bundle?) {
		super.onCreate(savedInstanceState)

		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			try {
				val channelId = "daily_reminder"
				val name = "Daily Reminder"
				val descriptionText = "Daily reminder to log sugar intake"
				val importance = NotificationManager.IMPORTANCE_HIGH
				val channel = NotificationChannel(channelId, name, importance)
				channel.description = descriptionText
				channel.enableVibration(true)
				channel.setShowBadge(true)

				// Try to set category to CATEGORY_ALARM via reflection to keep
				// compatibility with older platform SDKs that may not expose it.
				try {
					val method = channel.javaClass.getMethod("setCategory", String::class.java)
					method.invoke(channel, Notification.CATEGORY_ALARM)
				} catch (_: Exception) {
					// ignore if setCategory isn't available
				}

				val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
				notificationManager.createNotificationChannel(channel)
			} catch (e: Exception) {
				// Don't crash the app if channel creation fails; log to system log instead.
				e.printStackTrace()
			}
		}
	}
}
