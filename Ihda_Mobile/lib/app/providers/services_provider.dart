import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_services.dart';
import '../../features/tasbih/presentation/providers/tasbih_providers.dart';

class ServicesState {
  final List<String> serviceIds;
  final Set<String> disabledIds;
  final int columnCount; // 3 or 4

  const ServicesState({
    required this.serviceIds,
    required this.disabledIds,
    required this.columnCount,
  });

  ServicesState copyWith({
    List<String>? serviceIds,
    Set<String>? disabledIds,
    int? columnCount,
  }) {
    return ServicesState(
      serviceIds: serviceIds ?? this.serviceIds,
      disabledIds: disabledIds ?? this.disabledIds,
      columnCount: columnCount ?? this.columnCount,
    );
  }
}

class ServicesController extends StateNotifier<ServicesState> {
  final SharedPreferences _prefs;

  ServicesController(this._prefs)
      : super(const ServicesState(
            serviceIds: [], disabledIds: {}, columnCount: 4)) {
    _load();
  }

  static const String _keyOrder = 'services_custom_order';
  static const String _keyDisabled = 'services_disabled_ids';
  static const String _keyColumns = 'services_column_count';

  void _load() {
    final defaultIds = getAppServices().map((s) => s.id).toList();
    final savedOrder = _prefs.getStringList(_keyOrder);
    final savedDisabled = _prefs.getStringList(_keyDisabled) ?? [];
    final savedColumns = _prefs.getInt(_keyColumns) ?? 4;

    List<String> order = defaultIds;
    if (savedOrder != null && savedOrder.isNotEmpty) {
      final validIds =
          savedOrder.where((id) => defaultIds.contains(id)).toList();
      for (final id in defaultIds) {
        if (!validIds.contains(id)) {
          validIds.add(id);
        }
      }
      order = validIds;
    }

    state = ServicesState(
      serviceIds: order,
      disabledIds: savedDisabled.toSet(),
      columnCount: savedColumns,
    );
  }

  void reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.serviceIds.length) return;
    if (newIndex < 0 || newIndex >= state.serviceIds.length) return;

    final list = List<String>.from(state.serviceIds);
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = state.copyWith(serviceIds: list);
    _prefs.setStringList(_keyOrder, list);
  }

  void swapItems(String id1, String id2) {
    final list = List<String>.from(state.serviceIds);
    final idx1 = list.indexOf(id1);
    final idx2 = list.indexOf(id2);
    if (idx1 != -1 && idx2 != -1) {
      list[idx1] = id2;
      list[idx2] = id1;
      state = state.copyWith(serviceIds: list);
      _prefs.setStringList(_keyOrder, list);
    }
  }

  void toggleDisabled(String id) {
    final disabled = Set<String>.from(state.disabledIds);
    if (disabled.contains(id)) {
      disabled.remove(id);
    } else {
      disabled.add(id);
    }
    state = state.copyWith(disabledIds: disabled);
    _prefs.setStringList(_keyDisabled, disabled.toList());
  }

  void setColumnCount(int count) {
    state = state.copyWith(columnCount: count);
    _prefs.setInt(_keyColumns, count);
  }

  List<ServiceItem> getOrderedServices({bool includeDisabled = false}) {
    final allServices = getAppServices();
    final map = {for (var s in allServices) s.id: s};
    final ordered = state.serviceIds
        .where((id) => map.containsKey(id))
        .map((id) => map[id]!)
        .toList();

    if (includeDisabled) {
      return ordered;
    }
    return ordered.where((s) => !state.disabledIds.contains(s.id)).toList();
  }

  List<ServiceItem> getDisabledServices() {
    final allServices = getAppServices();
    final map = {for (var s in allServices) s.id: s};
    return state.serviceIds
        .where((id) => map.containsKey(id) && state.disabledIds.contains(id))
        .map((id) => map[id]!)
        .toList();
  }
}

final servicesControllerProvider =
    StateNotifierProvider<ServicesController, ServicesState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ServicesController(prefs);
});
