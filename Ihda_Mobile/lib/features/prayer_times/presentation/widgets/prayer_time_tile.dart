import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/app_date_utils.dart';
import '../../../notifications/domain/entities/notification_settings.dart';
import '../../../notifications/presentation/providers/notification_providers.dart';
import '../../../notifications/presentation/providers/notification_scheduler.dart';
import '../../domain/entities/prayer.dart';

enum _NotificationMode { sound, vibrate, silent }

class PrayerTimeTile extends ConsumerWidget {
  final Prayer prayer;
  final bool isCurrent;
  final bool isNext;

  const PrayerTimeTile({
    super.key,
    required this.prayer,
    this.isCurrent = false,
    this.isNext = false,
  });

  IconData get _prayerIcon {
    switch (prayer.type) {
      case PrayerType.fajr:
        return Icons.nightlight_round;
      case PrayerType.sunrise:
        return Icons.wb_twilight_rounded;
      case PrayerType.dhuhr:
        return Icons.wb_sunny_rounded;
      case PrayerType.asr:
        return Icons.wb_sunny_outlined;
      case PrayerType.maghrib:
        return Icons.wb_twilight_rounded;
      case PrayerType.isha:
        return Icons.dark_mode_rounded;
    }
  }

  String _getPrayerConfigId(PrayerType type) {
    switch (type) {
      case PrayerType.fajr:
        return 'fajr';
      case PrayerType.sunrise:
        return 'sunrise';
      case PrayerType.dhuhr:
        return 'dhuhr';
      case PrayerType.asr:
        return 'asr';
      case PrayerType.maghrib:
        return 'maghrib';
      case PrayerType.isha:
        return 'isha';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final highlighted = isCurrent || isNext;
    final primaryColor = Theme.of(context).colorScheme.primary;

    final detailedSettings = ref.watch(detailedNotificationSettingsProvider);
    final notifier = ref.read(detailedNotificationSettingsProvider.notifier);

    final String configId = _getPrayerConfigId(prayer.type);
    final config = detailedSettings.mainPrayers.firstWhere(
      (p) => p.id == configId,
      orElse: () => PrayerNotificationConfig(
        id: configId,
        name: prayer.type.label,
        enabled: true,
      ),
    );

    // Determine current notification mode
    final _NotificationMode mode;
    if (!config.enabled || (config.sound == NotificationSoundType.silent && !config.vibrate)) {
      mode = _NotificationMode.silent;
    } else if (config.sound == NotificationSoundType.silent && config.vibrate) {
      mode = _NotificationMode.vibrate;
    } else {
      mode = _NotificationMode.sound;
    }

    // Determine Icon and Color according to requirement:
    // 1. Silent: Bell with line through it (Icons.notifications_off_rounded) in grey
    // 2. Vibration: Bell / vibration lines (Icons.vibration_rounded) in Gold / Yellow (Color(0xFFF59E0B))
    // 3. Sound: Bell with active sound waves (Icons.notifications_active_rounded) in Primary / Active color
    final IconData bellIcon;
    final Color bellColor;
    final String modeLabel;

    switch (mode) {
      case _NotificationMode.sound:
        bellIcon = Icons.notifications_active_rounded;
        bellColor = AppColors.primary;
        modeLabel = 'Ovozli rejim';
        break;
      case _NotificationMode.vibrate:
        bellIcon = Icons.vibration_rounded;
        bellColor = const Color(0xFFF59E0B); // Yellow / Gold / Tilla rang
        modeLabel = 'Tebranishli rejim';
        break;
      case _NotificationMode.silent:
        bellIcon = Icons.notifications_off_rounded; // Ustida chiziq tortilgan qo'ng'iroqcha
        bellColor = isDark ? Colors.white38 : Colors.grey;
        modeLabel = 'Ovozsiz rejim';
        break;
    }

    void cycleMode() {
      switch (mode) {
        case _NotificationMode.sound:
          // Cycle to Vibrate mode
          notifier.setMainPrayerSound(configId, NotificationSoundType.silent);
          notifier.toggleMainPrayerVibrate(configId, true);
          notifier.toggleMainPrayer(configId, true);
          break;
        case _NotificationMode.vibrate:
          // Cycle to Silent mode
          notifier.setMainPrayerSound(configId, NotificationSoundType.silent);
          notifier.toggleMainPrayerVibrate(configId, false);
          notifier.toggleMainPrayer(configId, false);
          break;
        case _NotificationMode.silent:
          // Cycle to Sound mode
          notifier.setMainPrayerSound(configId, NotificationSoundType.azaan);
          notifier.toggleMainPrayerVibrate(configId, true);
          notifier.toggleMainPrayer(configId, true);
          break;
      }
      rescheduleAllReminders(ref);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          // Icon Container
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: highlighted
                  ? primaryColor.withOpacity(0.18)
                  : (isDark ? Colors.white.withOpacity(0.08) : AppColors.surfaceMuted),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _prayerIcon,
              size: 18,
              color: highlighted
                  ? primaryColor
                  : (isDark ? Colors.white70 : AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: 12),

          // Prayer Label Name
          Expanded(
            child: Text(
              prayer.type.label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
                color: highlighted
                    ? primaryColor
                    : (isDark ? Colors.white : AppColors.textPrimary),
              ),
            ),
          ),

          // Next Badge
          if (isNext)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.accent.withOpacity(0.18),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'Keyingi',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.accent,
                ),
              ),
            ),

          // Prayer Exact Time
          Text(
            AppDateUtils.formatTime(prayer.time),
            style: TextStyle(
              fontSize: 15,
              fontWeight: highlighted ? FontWeight.w700 : FontWeight.w600,
              color: highlighted
                  ? primaryColor
                  : (isDark ? Colors.white : AppColors.textPrimary),
            ),
          ),
          const SizedBox(width: 10),

          // Interactive 3-Mode Notification Bell Icon Button
          InkWell(
            onTap: cycleMode,
            borderRadius: BorderRadius.circular(20),
            child: Tooltip(
              message: modeLabel,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bellColor.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  bellIcon,
                  size: 20,
                  color: bellColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
