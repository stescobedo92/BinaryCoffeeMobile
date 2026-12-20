package dev.binarycoffee.binary_coffee_mobile

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Home screen widget with the article of the day. The app leaves the articles
 * of the next weeks prepared, so it changes every day on its own.
 */
class DailyArticleWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = render(context)
        ids.forEach { manager.updateAppWidget(it, views) }
    }

    companion object {
        private const val PREFERENCES = "daily_article_widget"

        fun save(context: Context, label: String, picks: String) {
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .edit()
                .putString("label", label)
                .putString("picks", picks)
                .apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, DailyArticleWidget::class.java),
            )
            if (ids.isNotEmpty()) manager.updateAppWidget(ids, render(context))
        }

        private fun render(context: Context): RemoteViews {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            val pick = today(preferences.getString("picks", null))
            val views = RemoteViews(context.packageName, R.layout.daily_article_widget)
            views.setTextViewText(
                R.id.widget_label,
                preferences.getString("label", null)
                    ?: context.getString(R.string.daily_article_name),
            )
            views.setTextViewText(
                R.id.widget_title,
                pick?.optString("title") ?: context.getString(R.string.daily_article_empty),
            )
            views.setTextViewText(R.id.widget_author, pick?.optString("author").orEmpty())
            views.setViewVisibility(
                R.id.widget_author,
                if (pick == null) View.GONE else View.VISIBLE,
            )
            val intent = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            if (pick != null) {
                intent.action = Intent.ACTION_VIEW
                intent.data = Uri.Builder()
                    .scheme("binarycoffee")
                    .authority("post")
                    .appendPath(pick.optString("name"))
                    .build()
            }
            views.setOnClickPendingIntent(
                R.id.widget_root,
                PendingIntent.getActivity(
                    context,
                    0,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            return views
        }

        private fun today(picks: String?): JSONObject? {
            val list = try {
                JSONArray(picks ?: return null)
            } catch (_: JSONException) {
                return null
            }
            if (list.length() == 0) return null
            val day = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            for (i in 0 until list.length()) {
                val pick = list.getJSONObject(i)
                if (pick.optString("day") == day) return pick
            }
            // The app was not opened for weeks: go through the list again.
            val days = System.currentTimeMillis() / 86_400_000L
            return list.getJSONObject((days % list.length()).toInt())
        }
    }
}
