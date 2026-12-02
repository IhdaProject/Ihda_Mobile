import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_services.dart';
import '../core/localization/localization_provider.dart';
import '../features/settings/presentation/providers/settings_providers.dart';
import '../shared/widgets/design_background.dart';
import 'providers/services_provider.dart';
import 'theme/app_colors.dart';
import 'theme/app_spacing.dart';

class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  bool _isEditMode = false;

  @override
  Widget build(BuildContext context) {
    final servicesState = ref.watch(servicesControllerProvider);
    final servicesNotifier = ref.read(servicesControllerProvider.notifier);

    final activeServices = servicesNotifier.getOrderedServices(includeDisabled: false);
    final disabledServices = servicesNotifier.getDisabledServices();

    final fontScale = MediaQuery.textScalerOf(context).scale(1.0);
    final crossAxisCount = servicesState.columnCount; // 3 or 4
    final gridRatio = crossAxisCount == 3
        ? (fontScale > 1.1 ? 0.95 : 1.05)
        : (fontScale > 1.1 ? 0.75 : 0.85);

    return Scaffold(
      body: DesignBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header Row: Title + Pencil / Save Action Button (Requirement 4)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                key: const ValueKey('more_header'),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'more'.tr(ref),
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    // Pencil / Save Icon Button
                    IconButton(
                      icon: Icon(
                        _isEditMode ? Icons.check_circle_rounded : Icons.edit_rounded,
                        color: AppColors.primary,
                        size: 26,
                      ),
                      tooltip: _isEditMode ? 'Saqlash' : 'Tahrirlash',
                      onPressed: () {
                        setState(() {
                          _isEditMode = !_isEditMode;
                        });
                      },
                    ),
                  ],
                ),
              ),

              // Edit Mode Toolbar (Column count switcher 3/4 + Instructions)
              if (_isEditMode)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 4,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.grid_view_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Ustunlar soni:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        // 3 / 4 Column selector
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              _ColumnCountButton(
                                count: 3,
                                isSelected: crossAxisCount == 3,
                                onTap: () => servicesNotifier.setColumnCount(3),
                              ),
                              _ColumnCountButton(
                                count: 4,
                                isSelected: crossAxisCount == 4,
                                onTap: () => servicesNotifier.setColumnCount(4),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Active Mini-apps Grid
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: AppSpacing.md,
                        crossAxisSpacing: AppSpacing.md,
                        childAspectRatio: gridRatio,
                      ),
                      itemCount: activeServices.length,
                      itemBuilder: (context, index) {
                        final item = activeServices[index];

                        if (!_isEditMode) {
                          return GestureDetector(
                            key: ValueKey(item.id),
                            onTap: () => item.onTap(context, ref),
                            onLongPress: () => setState(() => _isEditMode = true),
                            child: _ServiceTile(
                              item: item,
                              isEditMode: false,
                            ),
                          );
                        }

                        // In Edit Mode: DragTarget + LongPressDraggable / Draggable for swapping items
                        return DragTarget<String>(
                          onWillAccept: (incomingId) =>
                              incomingId != null && incomingId != item.id,
                          onAccept: (incomingId) {
                            servicesNotifier.swapItems(incomingId, item.id);
                          },
                          builder: (context, candidateData, rejectedData) {
                            return LongPressDraggable<String>(
                              data: item.id,
                              feedback: Material(
                                color: Colors.transparent,
                                child: Opacity(
                                  opacity: 0.85,
                                  child: SizedBox(
                                    width: 80,
                                    height: 80,
                                    child: _ServiceTile(
                                      item: item,
                                      isEditMode: true,
                                    ),
                                  ),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.25,
                                child: _ServiceTile(
                                  item: item,
                                  isEditMode: true,
                                ),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: candidateData.isNotEmpty
                                      ? Border.all(
                                          color: AppColors.primary,
                                          width: 2,
                                        )
                                      : null,
                                ),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    _ServiceTile(
                                      item: item,
                                      isEditMode: true,
                                    ),
                                    // Disable / Hide button (Eye off icon)
                                    Positioned(
                                      top: -4,
                                      right: -4,
                                      child: InkWell(
                                        onTap: () => servicesNotifier.toggleDisabled(item.id),
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: const BoxDecoration(
                                            color: Colors.redAccent,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.visibility_off_rounded,
                                            size: 14,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),

                    // Disabled / Hidden Services Section (ONLY in Edit Mode if any are disabled)
                    if (_isEditMode && disabledServices.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      const Divider(),
                      const SizedBox(height: 8),
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          'Yashirilgan ilovalar (Qayta yoqish uchun bosing):',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          mainAxisSpacing: AppSpacing.md,
                          crossAxisSpacing: AppSpacing.md,
                          childAspectRatio: gridRatio,
                        ),
                        itemCount: disabledServices.length,
                        itemBuilder: (context, index) {
                          final item = disabledServices[index];
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Opacity(
                                opacity: 0.5,
                                child: _ServiceTile(
                                  item: item,
                                  isEditMode: false,
                                ),
                              ),
                              // Enable button (Add/Visibility icon)
                              Positioned(
                                top: -4,
                                right: -4,
                                child: InkWell(
                                  onTap: () => servicesNotifier.toggleDisabled(item.id),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.green,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.add_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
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

class _ColumnCountButton extends StatelessWidget {
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const _ColumnCountButton({
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '$count',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: isSelected ? Colors.white : AppColors.primary,
          ),
        ),
      ),
    );
  }
}

class _ServiceTile extends ConsumerWidget {
  final ServiceItem item;
  final bool isEditMode;

  const _ServiceTile({
    required this.item,
    required this.isEditMode,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fontScale = MediaQuery.textScalerOf(context).scale(1.0);
    final boxSize = max(58.0, 58.0 * fontScale);
    final iconSize = 28.0 * fontScale;

    final settings = ref.watch(settingsControllerProvider).valueOrNull;
    final isLocked = settings?.lockedMiniApps.contains(item.id) ?? false;

    return Stack(
      alignment: Alignment.center,
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: boxSize,
              height: boxSize,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: isEditMode ? 0.2 : 0.12),
                borderRadius: BorderRadius.circular(16),
                border: isEditMode
                    ? Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.6),
                        width: 1.5,
                      )
                    : null,
              ),
              child: Icon(
                item.icon,
                color: Theme.of(context).colorScheme.primary,
                size: iconSize,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.getLabel(ref),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                  ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        if (isLocked)
          Positioned(
            top: 2,
            right: 4,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_rounded,
                size: 12,
                color: Colors.white,
              ),
            ),
          ),
        if (isEditMode)
          Positioned(
            top: 2,
            left: 4,
            child: GestureDetector(
              onTap: () {
                ref.read(settingsControllerProvider.notifier).toggleMiniAppLock(item.id);
              },
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isLocked ? Colors.red : Colors.grey.shade700,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
