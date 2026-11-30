import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/blurred_bottom_sheet.dart';
import '../../../../shared/widgets/design_background.dart';
import '../../domain/entities/notification_settings.dart';
import '../providers/notification_providers.dart';
import '../providers/notification_scheduler.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  bool _hasPermission = false;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final ds = ref.read(notificationDataSourceProvider);
    final granted = await ds.hasPermissions();
    if (mounted) {
      setState(() {
        _hasPermission = granted;
      });
    }
  }

  Future<bool> _ensurePermission() async {
    final ds = ref.read(notificationDataSourceProvider);
    final granted = await ds.hasPermissions();
    if (!granted) {
      final reqGranted = await ds.requestPermissions();
      if (mounted) {
        setState(() {
          _hasPermission = reqGranted;
        });
      }
      return reqGranted;
    }
    return true;
  }

  Future<void> _pickCustomAudioFile(
      PrayerNotificationConfig prayer, bool isMainPrayer) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'm4a', 'wav', 'ogg', 'aac', 'flac'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        String? savedPath;

        if (file.path != null && file.path!.isNotEmpty) {
          final source = File(file.path!);
          final root = await getApplicationSupportDirectory();
          final directory = Directory('${root.path}/notification_audio');
          await directory.create(recursive: true);
          savedPath =
              '${directory.path}/${DateTime.now().microsecondsSinceEpoch}_${file.name}';
          await source.copy(savedPath);
        } else if (file.bytes != null) {
          final root = await getApplicationSupportDirectory();
          final directory = Directory('${root.path}/notification_audio');
          await directory.create(recursive: true);
          savedPath =
              '${directory.path}/${DateTime.now().microsecondsSinceEpoch}_${file.name}';
          await File(savedPath).writeAsBytes(file.bytes!);
        }

        if (savedPath != null) {
          final notifier =
              ref.read(detailedNotificationSettingsProvider.notifier);
          if (isMainPrayer) {
            notifier.setMainPrayerSound(
              prayer.id,
              NotificationSoundType.customDevice,
              customAudioName: savedPath,
            );
          } else {
            notifier.setNaflPrayerSound(
              prayer.id,
              NotificationSoundType.customDevice,
              customAudioName: savedPath,
            );
          }
          await rescheduleAllReminders(ref);
        }
      }
    } catch (_) {}
  }

  Future<void> _testSound(PrayerNotificationConfig prayer) async {
    await _ensurePermission();
    try {
      final ds = ref.read(notificationDataSourceProvider);
      final title = prayer.formatTitle(prayer.name, '12:30');
      final body = prayer.formatBody(prayer.name, '12:30');

      await ds.showImmediateTestNotification(
        title: title,
        body: body,
        soundType: prayer.sound,
        customAudioPath: prayer.customAudioName,
        vibrate: prayer.vibrate,
        targetRoute: prayer.targetRoute,
        payload: '{"prayerId":"${prayer.id}","test":true}',
      );
    } catch (_) {}
  }

  void _showPrayerSettingsBottomSheet(
      PrayerNotificationConfig prayer, bool isMainPrayer) {
    showBlurredBottomSheet(
      context: context,
      child: _PrayerConfigSheet(
        prayer: prayer,
        isMainPrayer: isMainPrayer,
        onPickCustomAudio: () => _pickCustomAudioFile(prayer, isMainPrayer),
        onTestSound: () => _testSound(prayer),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(detailedNotificationSettingsProvider);
    final notifier = ref.read(detailedNotificationSettingsProvider.notifier);

    return Scaffold(
      body: DesignBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Text(
                        'Bildirishnomalar',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  children: [
                    // Global Switch Card
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        title: const Text(
                          'Barcha bildirishnomalar',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        value: settings.globalEnabled,
                        activeColor: AppColors.primary,
                        onChanged: (val) async {
                          if (val) {
                            await _ensurePermission();
                          }
                          notifier.toggleGlobal(val);
                          rescheduleAllReminders(ref);
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (settings.globalEnabled) ...[
                      // Farz namoz vaqtlari
                      const _SectionHeader('Farz namoz vaqtlari'),
                      const SizedBox(height: AppSpacing.xs),
                      for (final prayer in settings.mainPrayers)
                        _PrayerTile(
                          prayer: prayer,
                          onTap: () =>
                              _showPrayerSettingsBottomSheet(prayer, true),
                          onToggle: (v) async {
                            if (v) {
                              await _ensurePermission();
                            }
                            notifier.toggleMainPrayer(prayer.id, v);
                            rescheduleAllReminders(ref);
                          },
                        ),

                      const SizedBox(height: AppSpacing.md),

                      // Nafil namozlar
                      const _SectionHeader('Nafil va eslatmalar'),
                      const SizedBox(height: AppSpacing.xs),
                      for (final prayer in settings.naflPrayers)
                        _PrayerTile(
                          prayer: prayer,
                          onTap: () =>
                              _showPrayerSettingsBottomSheet(prayer, false),
                          onToggle: (v) async {
                            if (v) {
                              await _ensurePermission();
                            }
                            notifier.toggleNaflPrayer(prayer.id, v);
                            rescheduleAllReminders(ref);
                          },
                        ),

                      const SizedBox(height: AppSpacing.md),

                      // App & Community Notifications
                      const _SectionHeader('Ilova xabarlari'),
                      const SizedBox(height: AppSpacing.xs),
                      Card(
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Column(
                          children: [
                            SwitchListTile(
                              title: const Text(
                                'Ilova yangiliklari',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              secondary: const Icon(
                                Icons.newspaper_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                              value: settings.appNewsEnabled,
                              activeColor: AppColors.primary,
                              onChanged: notifier.toggleAppNews,
                            ),
                            const Divider(height: 1),
                            SwitchListTile(
                              title: const Text(
                                'Hamjamiyat (Community)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              secondary: const Icon(
                                Icons.groups_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                              value: settings.communityPostsEnabled,
                              activeColor: AppColors.primary,
                              onChanged: notifier.toggleCommunityPosts,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 2),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _PrayerTile extends StatelessWidget {
  final PrayerNotificationConfig prayer;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  const _PrayerTile({
    required this.prayer,
    required this.onTap,
    required this.onToggle,
  });

  String get _offsetString {
    final secs = prayer.offsetSeconds;
    final absSecs = secs.abs();
    final mins = absSecs ~/ 60;
    final remSecs = absSecs % 60;

    final String mStr = mins.toString().padLeft(2, '0');
    final String sStr = remSecs.toString().padLeft(2, '0');
    final String timeStr = '$mStr:$sStr';

    if (secs == 0) return '00:00';
    return secs < 0 ? '-$timeStr' : '+$timeStr';
  }

  @override
  Widget build(BuildContext context) {
    final bool isSilent = prayer.sound == NotificationSoundType.silent;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      elevation: 1,
      child: InkWell(
        onTap: prayer.enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                prayer.enabled
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_rounded,
                color: prayer.enabled ? AppColors.primary : Colors.grey,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prayer.name,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: prayer.enabled
                            ? AppColors.textPrimary
                            : Colors.grey,
                      ),
                    ),
                    if (prayer.enabled) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          // Sound / Silent Icon Badge
                          _IconBadge(
                            icon: isSilent
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            label: isSilent ? 'Ovozsiz' : prayer.soundChipLabel,
                            color: isSilent ? Colors.orange : AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          // Vibration Icon Badge
                          _IconBadge(
                            icon: Icons.vibration_rounded,
                            label: prayer.vibrate ? 'Tebranish' : 'Yo\'q',
                            color: prayer.vibrate
                                ? AppColors.primary
                                : Colors.grey,
                          ),
                          const SizedBox(width: 6),
                          // Time Offset Icon Badge
                          _IconBadge(
                            icon: Icons.schedule_rounded,
                            label: _offsetString,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (prayer.enabled)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.grey,
                  size: 18,
                ),
              Switch(
                value: prayer.enabled,
                onChanged: onToggle,
                activeColor: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _IconBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerConfigSheet extends ConsumerStatefulWidget {
  final PrayerNotificationConfig prayer;
  final bool isMainPrayer;
  final VoidCallback onPickCustomAudio;
  final VoidCallback onTestSound;

  const _PrayerConfigSheet({
    required this.prayer,
    required this.isMainPrayer,
    required this.onPickCustomAudio,
    required this.onTestSound,
  });

  @override
  ConsumerState<_PrayerConfigSheet> createState() => _PrayerConfigSheetState();
}

class _PrayerConfigSheetState extends ConsumerState<_PrayerConfigSheet> {
  late bool _vibrate;
  late NotificationSoundType _selectedSound;
  late int _offsetMinutes;
  late int _offsetSecondsRem; // 0, 15, 30, 45 (or -45..+45)

  final List<int> _secOptions = [-45, -30, -15, 0, 15, 30, 45];

  @override
  void initState() {
    super.initState();
    _vibrate = widget.prayer.vibrate;
    _selectedSound = widget.prayer.sound;

    final totalSecs = widget.prayer.offsetSeconds;
    _offsetMinutes = totalSecs ~/ 60;
    _offsetSecondsRem = totalSecs % 60;
    if (!_secOptions.contains(_offsetSecondsRem)) {
      _offsetSecondsRem = 0;
    }
  }

  void _updateConfig({
    NotificationSoundType? sound,
    bool? vibrate,
    int? offsetMinutes,
    int? offsetSecondsRem,
  }) {
    final notifier = ref.read(detailedNotificationSettingsProvider.notifier);
    final id = widget.prayer.id;

    if (sound != null) {
      setState(() => _selectedSound = sound);
      if (widget.isMainPrayer) {
        notifier.setMainPrayerSound(id, sound);
      } else {
        notifier.setNaflPrayerSound(id, sound);
      }
    }

    if (vibrate != null) {
      setState(() => _vibrate = vibrate);
      if (widget.isMainPrayer) {
        notifier.toggleMainPrayerVibrate(id, vibrate);
      } else {
        notifier.toggleNaflPrayerVibrate(id, vibrate);
      }
    }

    final newMins = offsetMinutes ?? _offsetMinutes;
    final newSecsRem = offsetSecondsRem ?? _offsetSecondsRem;

    if (offsetMinutes != null || offsetSecondsRem != null) {
      setState(() {
        _offsetMinutes = newMins;
        _offsetSecondsRem = newSecsRem;
      });
      final totalSecs = (newMins * 60) + newSecsRem;
      if (widget.isMainPrayer) {
        notifier.setMainPrayerOffsetSeconds(id, totalSecs);
      } else {
        notifier.setNaflPrayerOffsetSeconds(id, totalSecs);
      }
    }

    rescheduleAllReminders(ref);
  }

  String _formatTotalOffset() {
    final totalSecs = (_offsetMinutes * 60) + _offsetSecondsRem;
    final absSecs = totalSecs.abs();
    final m = absSecs ~/ 60;
    final s = absSecs % 60;
    final mStr = m.toString().padLeft(2, '0');
    final sStr = s.toString().padLeft(2, '0');
    if (totalSecs == 0) return '00:00';
    return totalSecs < 0 ? '-$mStr:$sStr' : '+$mStr:$sStr';
  }

  @override
  Widget build(BuildContext context) {
    final currentPrayer = widget.isMainPrayer
        ? ref
            .watch(detailedNotificationSettingsProvider)
            .mainPrayers
            .firstWhere((p) => p.id == widget.prayer.id)
        : ref
            .watch(detailedNotificationSettingsProvider)
            .naflPrayers
            .firstWhere((p) => p.id == widget.prayer.id);

    final bool isSilent = _selectedSound == NotificationSoundType.silent;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // Header: Prayer Name + Close Button
          Row(
            children: [
              Text(
                widget.prayer.name,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Row 1: Ovozsiz & Tebranish Icon Toggles
          Row(
            children: [
              // Ovozsiz Toggle
              Expanded(
                child: InkWell(
                  onTap: () {
                    if (isSilent) {
                      _updateConfig(sound: NotificationSoundType.azaan);
                    } else {
                      _updateConfig(sound: NotificationSoundType.silent);
                    }
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isSilent
                          ? AppColors.primary.withOpacity(0.12)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSilent
                            ? AppColors.primary
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isSilent
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          size: 16,
                          color: isSilent
                              ? AppColors.primary
                              : Colors.grey.shade700,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Ovozsiz',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isSilent
                                ? AppColors.primary
                                : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Tebranish Toggle
              Expanded(
                child: InkWell(
                  onTap: () => _updateConfig(vibrate: !_vibrate),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: _vibrate
                          ? AppColors.primary.withOpacity(0.12)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            _vibrate ? AppColors.primary : Colors.grey.shade300,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.vibration_rounded,
                          size: 16,
                          color:
                              _vibrate ? AppColors.primary : Colors.grey.shade500,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Tebranish',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color:
                                _vibrate ? AppColors.primary : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Row 2: Sound choices (Standart, Signal, Telefondan tanlash)
          if (!isSilent) ...[
            Row(
              children: [
                _SoundChip(
                  title: 'Standart',
                  icon: Icons.notifications_none_rounded,
                  selected:
                      _selectedSound == NotificationSoundType.defaultSound,
                  onTap: () =>
                      _updateConfig(sound: NotificationSoundType.defaultSound),
                ),
                const SizedBox(width: 6),
                _SoundChip(
                  title: 'Signal',
                  icon: Icons.volume_up_rounded,
                  selected: _selectedSound == NotificationSoundType.azaan,
                  onTap: () =>
                      _updateConfig(sound: NotificationSoundType.azaan),
                ),
                const SizedBox(width: 6),
                _SoundChip(
                  title: currentSoundIsCustom(currentPrayer)
                      ? currentPrayer.soundChipLabel
                      : 'Fayldan',
                  icon: Icons.folder_open_rounded,
                  selected:
                      _selectedSound == NotificationSoundType.customDevice,
                  onTap: () => widget.onPickCustomAudio(),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],

          // Time Offset Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Vaqtni surish',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Text(
                _formatTotalOffset(),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Compact 80px CupertinoPicker for Minutes & Seconds
          Container(
            height: 80,
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                // Minutes Wheel
                Expanded(
                  child: CupertinoPicker(
                    itemExtent: 28,
                    scrollController: FixedExtentScrollController(
                      initialItem: (_offsetMinutes + 30).clamp(0, 60),
                    ),
                    onSelectedItemChanged: (index) {
                      _updateConfig(offsetMinutes: index - 30);
                    },
                    children: List.generate(61, (index) {
                      final m = index - 30;
                      final String label =
                          m == 0 ? '0m' : (m < 0 ? '${m}m' : '+$m m');
                      return Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: m == _offsetMinutes
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: m == _offsetMinutes
                                ? AppColors.primary
                                : AppColors.textPrimary,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                Container(width: 1, height: 36, color: Colors.grey.shade300),
                // Seconds Wheel
                Expanded(
                  child: CupertinoPicker(
                    itemExtent: 28,
                    scrollController: FixedExtentScrollController(
                      initialItem:
                          _secOptions.indexOf(_offsetSecondsRem).clamp(0, 6),
                    ),
                    onSelectedItemChanged: (index) {
                      _updateConfig(offsetSecondsRem: _secOptions[index]);
                    },
                    children: List.generate(_secOptions.length, (index) {
                      final s = _secOptions[index];
                      final String label =
                          s == 0 ? '0s' : (s < 0 ? '${s}s' : '+$s s');
                      return Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: s == _offsetSecondsRem
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: s == _offsetSecondsRem
                                ? AppColors.primary
                                : AppColors.textPrimary,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Test sound button (silent test, no toast popup)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                side: const BorderSide(color: AppColors.primary),
              ),
              icon: const Icon(Icons.play_arrow_rounded,
                  size: 18, color: AppColors.primary),
              label: const Text(
                'Sinash',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              onPressed: widget.onTestSound,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  bool currentSoundIsCustom(PrayerNotificationConfig config) {
    return config.sound == NotificationSoundType.customDevice &&
        config.customAudioName != null &&
        config.customAudioName!.isNotEmpty;
  }
}

class _SoundChip extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SoundChip({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary.withOpacity(0.12)
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.primary : Colors.grey.shade300,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AppColors.primary : Colors.grey.shade700,
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: selected ? AppColors.primary : AppColors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
