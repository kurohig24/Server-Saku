package id.apps.serversaku

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.widget.RemoteViews

/**
 * Widget layar utama: status server terakhir, CPU/RAM/disk, dan hitung mundur
 * backup berikutnya (02:30).
 */
class ServerSakuWidget : AppWidgetProvider() {
    companion object {
        private const val PREFS = "serversaku_widget"

        fun update(context: Context, data: Map<String, Any?>) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            prefs.edit().apply {
                putString("name", data["name"] as? String ?: "ServerSaku")
                putString("host", data["host"] as? String ?: "—")
                putBoolean("online", data["online"] as? Boolean ?: false)
                putInt("cpu", (data["cpu"] as? Number)?.toInt() ?: 0)
                putInt("mem", (data["mem"] as? Number)?.toInt() ?: 0)
                putInt("disk", (data["disk"] as? Number)?.toInt() ?: 0)
                putString("uptime", data["uptime"] as? String ?: "—")
                putString("updatedAt", data["updatedAt"] as? String ?: "")
                putLong("updatedEpoch", (data["updatedAtEpoch"] as? Number)?.toLong() ?: System.currentTimeMillis())
                putLong("nextBackup", (data["nextBackup"] as? Number)?.toLong() ?: 0L)
            }.apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                android.content.ComponentName(context, ServerSakuWidget::class.java)
            )
            for (id in ids) render(context, manager, id)
        }

        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.serversaku_widget)
            val online = prefs.getBoolean("online", false)
            views.setTextViewText(
                R.id.widget_name,
                prefs.getString("name", "ServerSaku")
            )
            views.setTextViewText(
                R.id.widget_host,
                prefs.getString("host", "—")
            )
            views.setTextViewText(
                R.id.widget_status,
                if (online) "● Online" else "● Offline"
            )
            views.setTextColor(
                R.id.widget_status,
                if (online) 0xFF8FE388.toInt() else 0xFFFF7B7B.toInt()
            )
            views.setTextViewText(R.id.widget_cpu, "${prefs.getInt("cpu", 0)}%")
            views.setTextViewText(R.id.widget_mem, "${prefs.getInt("mem", 0)}%")
            views.setTextViewText(R.id.widget_disk, "${prefs.getInt("disk", 0)}%")
            val updated = prefs.getString("updatedAt", "").orEmpty()
            val updatedEpoch = prefs.getLong("updatedEpoch", 0L)
            val stale = updatedEpoch > 0L &&
                System.currentTimeMillis() - updatedEpoch > 5 * 60 * 1000L
            views.setTextViewText(
                R.id.widget_updated,
                when {
                    updated.isEmpty() -> "Belum ada data"
                    stale -> "Data lama • $updated"
                    else -> "Diperbarui $updated"
                }
            )
            if (stale) {
                views.setTextViewText(R.id.widget_status, "● Data lama")
                views.setTextColor(R.id.widget_status, 0xFFFFD84D.toInt())
            }
            val nextBackup = prefs.getLong("nextBackup", 0L)
            val remaining = nextBackup - System.currentTimeMillis()
            if (remaining > 0L) {
                // Chronometer memakai baseline elapsedRealtime, bukan epoch
                // wall-clock. Konversi dulu supaya hitung mundurnya benar.
                views.setChronometerCountDown(R.id.widget_backup, true)
                views.setChronometer(
                    R.id.widget_backup,
                    SystemClock.elapsedRealtime() + remaining,
                    "Backup %s",
                    true
                )
            } else {
                views.setTextViewText(R.id.widget_backup, "Backup 02:30")
            }

            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, open)
            manager.updateAppWidget(id, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) render(context, appWidgetManager, id)
    }
}
