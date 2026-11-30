package uz.ihda.mobile

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.Calendar

class FinanceAppWidgetProvider : AppWidgetProvider() {

    private val rules = listOf(
        "💡 Daromadingizning 20% qismini har doim jamg'aring",
        "💡 Zaruriy xarajatlarni daromadning 50% dan oshirmang",
        "💡 Har kuni oz bo'lsa ham sadaqa qilishni odat qiling",
        "💡 Keraksiz istaklarga sarflashdan oldin 1 o'ylab ko'ring",
        "💡 Kelajakdagi maqsadlaringiz uchun moliyaviy yostiqcha yarating"
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.finance_widget_layout)

            // Select rotating rule based on day of year
            val dayOfYear = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
            val rule = rules[dayOfYear % rules.size]
            views.setTextViewText(R.id.widget_rule, rule)

            // Intent to open app for income
            val incomeIntent = Intent(context, MainActivity::class.java).apply {
                putExtra("targetRoute", "/finance")
                putExtra("action", "add_income")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val incomePendingIntent = PendingIntent.getActivity(
                context, 101, incomeIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.btn_income, incomePendingIntent)

            // Intent to open app for expense
            val expenseIntent = Intent(context, MainActivity::class.java).apply {
                putExtra("targetRoute", "/finance")
                putExtra("action", "add_expense")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val expensePendingIntent = PendingIntent.getActivity(
                context, 102, expenseIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.btn_expense, expensePendingIntent)

            // Intent to open app on container tap
            val mainIntent = Intent(context, MainActivity::class.java).apply {
                putExtra("targetRoute", "/finance")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val mainPendingIntent = PendingIntent.getActivity(
                context, 103, mainIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_container, mainPendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
