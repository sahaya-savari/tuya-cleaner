import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/storage_repository.dart';
import '../models/cleaner_modules.dart';
import '../models/storage_models.dart';
import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';

@immutable
class CleanupOutcome {
  const CleanupOutcome({
    required this.deleted,
    required this.trashed,
    required this.skipped,
    required this.failed,
    required this.bytesFreed,
  });

  final int deleted;
  final int trashed;
  final int skipped;
  final int failed;
  final int bytesFreed;
}

class CleanerController extends ChangeNotifier {
  CleanerController({StorageScannerRepository? repository, this._bridge})
    : _repository =
          repository ??
          (defaultTargetPlatform == TargetPlatform.android
              ? const RealDeviceRepository()
              : SimulatedStorageRepository()) {
    _devices = _repository.loadInitialDevices();
    _schedules = _repository.loadInitialSchedules();
    _exclusions = List<ExclusionRule>.from(_defaultExclusions);
    _selectedDeviceId = _devices.first.id;
    _restoreState();
    if (defaultTargetPlatform == TargetPlatform.android &&
        _repository is RealDeviceRepository) {
      unawaited(refreshRealDeviceInfo());
    }
  }

  static const _prefsKeySchedules = 'tuya_schedules_v1';
  static const _prefsKeySelectedDevice = 'tuya_selected_device_v1';
  static const _prefsKeyAutoClean = 'tuya_auto_clean_v1';
  static const _prefsKeySafeMode = 'tuya_safe_mode_v1';
  static const _prefsKeyCleanedIds = 'tuya_cleaned_ids_v1';
  static const _prefsKeyExclusions = 'tuya_exclusions_v1';
  static const _prefsKeyCustomRules = 'tuya_custom_rules_v1';
  static const _prefsKeyReports = 'tuya_reports_v1';
  static const _prefsKeySwiperSessions = 'tuya_swiper_sessions_v1';
  static const _prefsKeySpaceSnapshots = 'tuya_space_snapshots_v1';
  static const _prefsKeyOnboardingDone = 'tuya_onboarding_done_v1';
  static const _prefsKeyLastScanItems = 'tuya_last_scan_items_v1';
  static const _prefsKeyLastScanTimeMs = 'tuya_last_scan_time_ms_v1';
  static const _prefsKeyThemeMode = 'tuya_theme_mode_v1';
  static const _prefsKeyFeatureTourSeen = 'tuya_feature_tour_seen_v1';

  int _lastScanTimeMs = 0;
  int get lastScanTimeMs => _lastScanTimeMs;
  bool get isLastScanStale =>
      _lastScanTimeMs > 0 &&
      DateTime.now().millisecondsSinceEpoch - _lastScanTimeMs >
          const Duration(hours: 24).inMilliseconds;

  static const List<ExclusionRule> _defaultExclusions = [
    ExclusionRule(
      id: 'ex_whatsapp',
      pathPrefix: '/WhatsApp/Databases',
      note: 'Protect local chat backups',
    ),
    ExclusionRule(
      id: 'ex_docs',
      pathPrefix: '/Documents',
      note: 'Never auto-clean personal documents',
    ),
  ];

  final StorageScannerRepository _repository;
  final NativeStorageBridge? _bridge;

  NativeStorageBridge get _nativeBridge => _bridge ?? NativeStorageBridge();

  String _realDeviceModel = '';
  String _realAndroidRelease = '';
  bool _shizukuReady = false;
  bool _shizukuInstalled = false;
  bool _shizukuRunning = false;

  String get realDeviceModel => _realDeviceModel;
  String get realAndroidRelease => _realAndroidRelease;
  bool get shizukuReady => _shizukuReady;
  bool get shizukuInstalled => _shizukuInstalled;
  bool get shizukuRunning => _shizukuRunning;

  Future<void> refreshRealDeviceInfo() async {
    try {
      final capsRes = await _nativeBridge.getCapabilities();
      final volsRes = await _nativeBridge.getVolumes();
      final schedStatus = await _nativeBridge.getSchedulerStatus();
      _autoCleanEnabled = schedStatus.enabled;
      if (capsRes.supported) {
        final c = capsRes.data;
        _realDeviceModel = c.deviceModel.trim();
        _realAndroidRelease = c.release.trim();
        _shizukuInstalled = c.shizukuInstalled;
        _shizukuRunning = c.shizukuRunning;
        _shizukuReady = c.shizukuPermissionGranted;
      }
      if (volsRes.supported && volsRes.data.isNotEmpty) {
        final primary = volsRes.data.first;
        final totalGb = (primary.totalBytes / (1024 * 1024 * 1024)).clamp(
          1.0,
          4096.0,
        );
        final usedGb = (primary.usedBytes / (1024 * 1024 * 1024)).clamp(
          0.0,
          totalGb,
        );
        final idx = _devices.indexWhere((d) => d.id == 'dev_live_android');
        final modelLabel = _realDeviceModel.isNotEmpty
            ? _realDeviceModel
            : 'This Android Device';
        final prev = idx >= 0 ? _devices[idx] : _devices.first;
        final updated = DeviceProfile(
          id: 'dev_live_android',
          name: modelLabel,
          type: DeviceType.androidPhone,
          totalStorageGb: totalGb,
          usedStorageGb: usedGb,
          lastScanLabel: prev.lastScanLabel,
          reclaimedTotalMb: prev.reclaimedTotalMb,
          weeklyBars: prev.weeklyBars,
          trendPercent: prev.trendPercent,
          items: prev.items,
        );
        if (idx >= 0) {
          _devices = [
            for (var i = 0; i < _devices.length; i++)
              i == idx ? updated : _devices[i],
          ];
        } else {
          _devices = [updated];
        }
        _selectedDeviceId = 'dev_live_android';
      }
      notifyListeners();
    } catch (_) {
      // Safe no-op on platforms without native bridge
    }
  }

  late List<DeviceProfile> _devices;
  late List<ScheduleTask> _schedules;
  late List<ExclusionRule> _exclusions;
  late String _selectedDeviceId;

  int _activeTab = 0;
  int _selectedDayIndex = DateTime.now().weekday - 1;
  String _searchQuery = '';
  CleanupCategoryId? _selectedCategoryFilter;

  ScanPhase _scanPhase = ScanPhase.idle;
  double _scanProgress = 0.0;
  String? _lastToastMessage;
  CleanupOutcome? _lastCleanupOutcome;
  bool _autoCleanEnabled = false;
  bool _safeModeEnabled = true;
  bool _onboardingDone = true;
  bool _onboardingLoaded = false;
  bool _featureTourSeen = true;
  String _themeModePreference = 'system';
  final Set<String> _cleanedItemIds = {};
  List<CustomCleanerRule> _customRules = [];
  List<CleaningReport> _reports = [];
  List<SwiperSessionRecord> _swiperSessions = [];
  List<SpaceSnapshot> _spaceSnapshots = [];

  // Getters
  int get activeTab => _activeTab;
  int get selectedDayIndex => _selectedDayIndex;
  String get searchQuery => _searchQuery;
  CleanupCategoryId? get selectedCategoryFilter => _selectedCategoryFilter;
  ScanPhase get scanPhase => _scanPhase;
  double get scanProgress => _scanProgress;
  String? get lastToastMessage => _lastToastMessage;
  CleanupOutcome? get lastCleanupOutcome => _lastCleanupOutcome;
  bool get autoCleanEnabled => _autoCleanEnabled;
  bool get safeModeEnabled => _safeModeEnabled;
  bool get onboardingDone => _onboardingDone;
  bool get onboardingLoaded => _onboardingLoaded;
  bool get featureTourSeen => _featureTourSeen;
  String get themeModePreference => _themeModePreference;

  Future<void> setThemeModePreference(String value) async {
    if (!const {'system', 'light', 'dark'}.contains(value) ||
        value == _themeModePreference) {
      return;
    }
    _themeModePreference = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKeyThemeMode, value);
    } catch (_) {}
  }

  Future<void> markFeatureTourSeen() async {
    _featureTourSeen = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKeyFeatureTourSeen, true);
    } catch (_) {}
  }

  Future<void> completeOnboarding({bool runScan = false}) async {
    _onboardingDone = true;
    _onboardingLoaded = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKeyOnboardingDone, true);
    } catch (_) {}
    if (runScan) {
      unawaited(runQuickScan());
    }
  }

  Future<void> replayOnboarding() async {
    _onboardingDone = false;
    _onboardingLoaded = true;
    notifyListeners();
  }

  List<DeviceProfile> get devices => List.unmodifiable(_devices);
  List<ExclusionRule> get exclusions => List.unmodifiable(_exclusions);
  List<CustomCleanerRule> get customRules => List.unmodifiable(_customRules);
  List<CleaningReport> get reports => List.unmodifiable(_reports);
  List<SwiperSessionRecord> get swiperSessions =>
      List.unmodifiable(_swiperSessions);
  List<SpaceSnapshot> get spaceSnapshots => List.unmodifiable(_spaceSnapshots);

  DeviceProfile get currentDevice => _devices.firstWhere(
    (d) => d.id == _selectedDeviceId,
    orElse: () => _devices.first,
  );

  bool isPathProtected(String path, {String? moduleId}) =>
      _exclusions.any((rule) => rule.appliesTo(moduleId) && rule.matches(path));

  List<String> exclusionsFor(String moduleId) => _exclusions
      .where((rule) => rule.enabled && rule.appliesTo(moduleId))
      .map((rule) => rule.pathPrefix)
      .toList();

  List<CleanupItem> get filteredItems {
    final query = _searchQuery.trim().toLowerCase();
    return currentDevice.items.where((item) {
      if (item.cleaned ||
          isPathProtected(item.path, moduleId: 'systemCleaner')) {
        return false;
      }
      if (_selectedCategoryFilter != null &&
          item.category != _selectedCategoryFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchName = item.name.toLowerCase().contains(query);
        final matchPath = item.path.toLowerCase().contains(query);
        final matchCat = item.category.title.toLowerCase().contains(query);
        return matchName || matchPath || matchCat;
      }
      return true;
    }).toList();
  }

  List<ScheduleTask> get schedulesForSelectedDay {
    return _schedules
        .where(
          (s) =>
              s.deviceId == currentDevice.id && s.dayIndex == _selectedDayIndex,
        )
        .toList()
      ..sort((a, b) => a.startHour.compareTo(b.startHour));
  }

  int get totalReclaimedAllDevicesMb =>
      _devices.fold(0, (sum, d) => sum + d.reclaimedTotalMb);

  int categorySizeMb(CleanupCategoryId category) => currentDevice.items
      .where(
        (i) =>
            !i.cleaned &&
            !isPathProtected(i.path, moduleId: 'systemCleaner') &&
            i.category == category,
      )
      .fold(0, (sum, i) => sum + i.sizeMb);

  void clearToast() {
    _lastToastMessage = null;
  }

  void clearCleanupOutcome() {
    _lastCleanupOutcome = null;
  }

  void setTab(int index) {
    if (_activeTab == index) return;
    _activeTab = index;
    notifyListeners();
  }

  void setSelectedDay(int dayIndex) {
    _selectedDayIndex = dayIndex.clamp(0, 6);
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setCategoryFilter(CleanupCategoryId? category) {
    _selectedCategoryFilter = category;
    notifyListeners();
  }

  void selectDevice(String deviceId) {
    if (_selectedDeviceId == deviceId) return;
    _selectedDeviceId = deviceId;
    _selectedCategoryFilter = null;
    _searchQuery = '';
    _scanPhase = ScanPhase.idle;
    _scanProgress = 0.0;
    _persistState();
    notifyListeners();
  }

  void toggleAutoClean(bool value) {
    _autoCleanEnabled = value;
    _persistState();
    notifyListeners();
  }

  void toggleSafeMode(bool value) {
    _safeModeEnabled = value;
    _persistState();
    notifyListeners();
  }

  Future<void> _syncNativeSchedulerConfig() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final active = exclusionsFor('systemCleaner');
    try {
      await _nativeBridge.syncSchedulerConfig(
        exclusions: active,
        customRules: _customRules,
      );
    } catch (_) {
      // Safe no-op when native channel is unavailable
    }
  }

  void addExclusionRule({
    required String pathPrefix,
    String note = '',
    Set<String>? moduleScopes,
  }) {
    final trimmed = pathPrefix.trim();
    if (trimmed.isEmpty) return;
    final rule = ExclusionRule(
      id: 'ex_${DateTime.now().millisecondsSinceEpoch}',
      pathPrefix: trimmed,
      note: note.trim().isEmpty ? 'Protected by user' : note.trim(),
      moduleScopes: moduleScopes,
    );
    _exclusions = [..._exclusions, rule];

    // Unselect any currently matched items across all devices.
    _devices = _devices.map((device) {
      final updated = device.items.map((item) {
        if (!item.cleaned &&
            rule.appliesTo('systemCleaner') &&
            rule.matches(item.path)) {
          return item.copyWith(selected: false);
        }
        return item;
      }).toList();
      return device.copyWith(items: updated);
    }).toList();

    _lastToastMessage = 'Protected "$trimmed"';
    _persistState();
    unawaited(_syncNativeSchedulerConfig());
    notifyListeners();
  }

  static bool isMandatoryExclusion(ExclusionRule rule) {
    final norm = rule.pathPrefix.replaceAll('\\', '/').toLowerCase();
    return rule.id == 'ex_whatsapp' ||
        rule.id == 'ex_docs' ||
        norm == '/whatsapp/databases' ||
        norm.endsWith('/whatsapp/databases') ||
        norm == '/documents' ||
        norm.endsWith('/documents');
  }

  static bool isLikelyMediaPath(String path) => isMediaFilePath(path);

  void toggleExclusionRule(String ruleId) {
    final target = _exclusions.where((r) => r.id == ruleId).firstOrNull;
    if (target == null || isMandatoryExclusion(target)) return;
    _exclusions = _exclusions
        .map((r) => r.id == ruleId ? r.copyWith(enabled: !r.enabled) : r)
        .toList();
    _persistState();
    unawaited(_syncNativeSchedulerConfig());
    notifyListeners();
  }

  void removeExclusionRule(String ruleId) {
    final target = _exclusions.where((r) => r.id == ruleId).firstOrNull;
    if (target == null || isMandatoryExclusion(target)) return;
    _exclusions = _exclusions.where((r) => r.id != ruleId).toList();
    _persistState();
    unawaited(_syncNativeSchedulerConfig());
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Custom SystemCleaner Rules (100% free in Tuya)
  // ---------------------------------------------------------------------------
  void addCustomRule(CustomCleanerRule rule) {
    if (!rule.isValid) return;
    _customRules = [..._customRules, rule];
    _lastToastMessage = 'Added rule "${rule.name}"';
    _persistState();
    unawaited(_syncNativeSchedulerConfig());
    notifyListeners();
  }

  void toggleCustomRule(String ruleId) {
    _customRules = _customRules
        .map((r) => r.id == ruleId ? r.copyWith(enabled: !r.enabled) : r)
        .toList();
    _persistState();
    unawaited(_syncNativeSchedulerConfig());
    notifyListeners();
  }

  void removeCustomRule(String ruleId) {
    _customRules = _customRules.where((r) => r.id != ruleId).toList();
    _persistState();
    unawaited(_syncNativeSchedulerConfig());
    notifyListeners();
  }

  String exportCustomRulesJson() => const JsonEncoder.withIndent('  ').convert({
    'schemaVersion': 1,
    'app': 'tuya-cleaner-custom-rules',
    'rules': _customRules.map((rule) => rule.toMap()).toList(),
  });

  bool importCustomRulesJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      final rawRules = decoded is List<dynamic>
          ? decoded
          : decoded is Map<String, dynamic>
          ? decoded['rules'] ?? decoded['customRules']
          : null;
      if (rawRules is! List<dynamic>) return false;
      final rules = rawRules
          .whereType<Map<String, dynamic>>()
          .map(CustomCleanerRule.fromJson)
          .where((rule) => rule.isValid)
          .toList();
      if (rules.length != rawRules.length) return false;
      _customRules = rules;
      _persistState();
      unawaited(_syncNativeSchedulerConfig());
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Cleaning Reports & History
  // ---------------------------------------------------------------------------
  void recordReport({
    required String tool,
    required int itemsAffected,
    required int bytesFreed,
    required String summary,
  }) {
    final entry = CleaningReport(
      id: 'rep_${DateTime.now().millisecondsSinceEpoch}',
      tool: tool,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      itemsAffected: itemsAffected,
      bytesFreed: bytesFreed,
      summary: summary,
    );
    _reports = [entry, ..._reports].take(100).toList();
    _persistState();
    notifyListeners();
  }

  void clearReports() {
    _reports = [];
    _persistState();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Unlimited Swiper Sessions (100% free & persistent in Tuya)
  // ---------------------------------------------------------------------------
  void saveSwiperSession(SwiperSessionRecord session) {
    final others = _swiperSessions.where((s) => s.id != session.id).toList();
    _swiperSessions = [session, ...others].take(50).toList();
    _persistState();
    notifyListeners();
  }

  void removeSwiperSession(String sessionId) {
    _swiperSessions = _swiperSessions.where((s) => s.id != sessionId).toList();
    _persistState();
    notifyListeners();
  }

  void recordSpaceSnapshot({required int freeBytes, required int totalBytes}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final snap = SpaceSnapshot(
      recordedAtMs: now,
      freeBytes: freeBytes,
      totalBytes: totalBytes,
    );
    _spaceSnapshots = [snap, ..._spaceSnapshots].take(60).toList();
    _persistState();
    notifyListeners();
  }

  /// Replaces/inserts a live Android device profile powered by real native scans
  /// so HomeScreen and the Cleaner Queue tab display actual device data.
  void syncWithLiveDevice({
    required List<StorageVolumeInfo> volumes,
    required List<Map<String, dynamic>> junkItems,
    required List<Map<String, dynamic>> corpseFolders,
    required List<AppCacheEntry> appCaches,
    List<DuplicateGroup> duplicateGroups = const [],
  }) {
    if (volumes.isEmpty) return;
    final primary = volumes.first;
    final liveItems = <CleanupItem>[];

    for (final item in junkItems) {
      final path = (item['path'] as String?) ?? '';
      if (path.isEmpty) continue;
      final sizeBytes = (item['sizeBytes'] as num?)?.toInt() ?? 0;
      liveItems.add(
        CleanupItem(
          id: 'live_j_${path.hashCode}',
          category: CleanupCategoryId.residuals,
          name: (item['name'] as String?) ?? 'Junk item',
          path: path,
          sizeMb: (sizeBytes / (1024 * 1024)).round().clamp(0, 999999),
          sizeBytes: sizeBytes,
          safeToClean: (item['safe'] as bool?) ?? false,
          lastModified: '${item['rule'] ?? 'junk'}',
          selected: (item['safe'] as bool?) ?? false,
        ),
      );
    }

    for (final folder in corpseFolders) {
      final path = (folder['path'] as String?) ?? '';
      if (path.isEmpty) continue;
      final sizeBytes = (folder['sizeBytes'] as num?)?.toInt() ?? 0;
      liveItems.add(
        CleanupItem(
          id: 'live_c_${path.hashCode}',
          category: CleanupCategoryId.corpses,
          name: (folder['name'] as String?) ?? 'Orphaned folder',
          path: path,
          sizeMb: (sizeBytes / (1024 * 1024)).round().clamp(0, 999999),
          sizeBytes: sizeBytes,
          safeToClean: false,
          lastModified: '${folder['source'] ?? 'leftover'}',
          selected: false,
        ),
      );
    }

    for (final cache in appCaches) {
      if (cache.cacheBytes <= 0) continue;
      final targetPath = cache.cleanablePath.isNotEmpty
          ? cache.cleanablePath
          : 'app://${cache.packageName}';
      liveItems.add(
        CleanupItem(
          id: 'live_a_${cache.packageName}',
          category: CleanupCategoryId.cache,
          name: '${cache.appLabel} cache',
          path: targetPath,
          sizeMb: (cache.cacheBytes / (1024 * 1024)).round().clamp(0, 999999),
          sizeBytes: cache.cacheBytes,
          safeToClean: cache.canCleanDirectly,
          lastModified: cache.canCleanDirectly ? 'Shizuku' : 'Manual settings',
          selected: cache.canCleanDirectly,
        ),
      );
    }

    for (final group in duplicateGroups) {
      for (final dupPath in group.safeAutoSelectPaths()) {
        liveItems.add(
          CleanupItem(
            id: 'live_d_${dupPath.hashCode}',
            category: CleanupCategoryId.duplicates,
            name: middleEllipsisFilename(dupPath, maxChars: 24),
            path: dupPath,
            sizeMb: (group.sizeBytes / (1024 * 1024)).round().clamp(0, 999999),
            sizeBytes: group.sizeBytes,
            safeToClean: !group.isSimilar,
            lastModified: group.isSimilar ? 'Similar - review' : 'Exact copy',
            selected: false,
          ),
        );
      }
    }

    _lastScanTimeMs = DateTime.now().millisecondsSinceEpoch;

    final liveId = 'dev_live_android';
    final totalGb = (primary.totalBytes / (1024 * 1024 * 1024)).clamp(
      1.0,
      4096.0,
    );
    final usedGb = (primary.usedBytes / (1024 * 1024 * 1024)).clamp(
      0.0,
      totalGb,
    );
    final existingIdx = _devices.indexWhere((d) => d.id == liveId);
    final reclaimedPrev = existingIdx >= 0
        ? _devices[existingIdx].reclaimedTotalMb
        : 0;

    final liveProfile = DeviceProfile(
      id: liveId,
      name: _realDeviceModel.isNotEmpty
          ? _realDeviceModel
          : 'This Android Device',
      type: DeviceType.androidPhone,
      totalStorageGb: totalGb,
      usedStorageGb: usedGb,
      lastScanLabel: 'Just now',
      reclaimedTotalMb: reclaimedPrev,
      weeklyBars: const [0.15, 0.15, 0.15, 0.15, 0.15, 0.15, 0.15, 0.15],
      trendPercent: 0.0,
      items: liveItems,
    );

    if (existingIdx >= 0) {
      _devices = [
        for (var i = 0; i < _devices.length; i++)
          i == existingIdx ? liveProfile : _devices[i],
      ];
    } else {
      _devices = [liveProfile, ..._devices];
    }
    _selectedDeviceId = liveId;
    recordSpaceSnapshot(
      freeBytes: primary.freeBytes,
      totalBytes: primary.totalBytes,
    );
  }

  // ---------------------------------------------------------------------------
  // Backup / Restore (JSON export & import - 100% free in Tuya)
  // ---------------------------------------------------------------------------
  String exportSettingsJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'schemaVersion': 1,
      'app': 'tuya-cleaner',
      'exportedAtMs': DateTime.now().millisecondsSinceEpoch,
      'autoCleanEnabled': _autoCleanEnabled,
      'safeModeEnabled': _safeModeEnabled,
      'exclusions': _exclusions.map((e) => e.toJson()).toList(),
      'customRules': _customRules.map((r) => r.toMap()).toList(),
      'schedules': _schedules.map((s) => s.toJson()).toList(),
      'swiperSessions': _swiperSessions.map((s) => s.toJson()).toList(),
    });
  }

  bool importSettingsJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      if (decoded['autoCleanEnabled'] is bool) {
        _autoCleanEnabled = decoded['autoCleanEnabled'] as bool;
      }
      if (decoded['safeModeEnabled'] is bool) {
        _safeModeEnabled = decoded['safeModeEnabled'] as bool;
      }
      final exList = decoded['exclusions'];
      if (exList is List<dynamic>) {
        _exclusions = exList
            .whereType<Map<String, dynamic>>()
            .map(ExclusionRule.fromJson)
            .toList();
      }
      final rulesList = decoded['customRules'];
      if (rulesList is List<dynamic>) {
        _customRules = rulesList
            .whereType<Map<String, dynamic>>()
            .map(CustomCleanerRule.fromJson)
            .toList();
      }
      final schList = decoded['schedules'];
      if (schList is List<dynamic>) {
        _schedules = schList
            .whereType<Map<String, dynamic>>()
            .map(ScheduleTask.fromJson)
            .toList();
      }
      final swList = decoded['swiperSessions'];
      if (swList is List<dynamic>) {
        _swiperSessions = swList
            .whereType<Map<String, dynamic>>()
            .map(SwiperSessionRecord.fromJson)
            .toList();
      }
      _lastToastMessage = 'Backup restored successfully';
      _persistState();
      unawaited(_syncNativeSchedulerConfig());
      notifyListeners();
      return true;
    } catch (_) {
      _lastToastMessage = 'Invalid backup file';
      notifyListeners();
      return false;
    }
  }

  void toggleItemSelection(String itemId) {
    final idx = _devices.indexWhere((d) => d.id == currentDevice.id);
    if (idx == -1) return;
    final updatedItems = _devices[idx].items.map((item) {
      if (item.id == itemId &&
          !isPathProtected(item.path, moduleId: 'systemCleaner')) {
        return item.copyWith(selected: !item.selected);
      }
      return item;
    }).toList();
    _devices[idx] = _devices[idx].copyWith(items: updatedItems);
    notifyListeners();
  }

  void selectAllSafeItems() {
    final idx = _devices.indexWhere((d) => d.id == currentDevice.id);
    if (idx == -1) return;
    final updatedItems = _devices[idx].items
        .map(
          (item) =>
              item.cleaned ||
                  isPathProtected(item.path, moduleId: 'systemCleaner')
              ? item.copyWith(selected: false)
              : item.copyWith(selected: item.safeToClean),
        )
        .toList();
    _devices[idx] = _devices[idx].copyWith(items: updatedItems);
    notifyListeners();
  }

  Future<void> runQuickScan() async {
    if (_scanPhase == ScanPhase.scanning || _scanPhase == ScanPhase.cleaning) {
      return;
    }
    _scanPhase = ScanPhase.scanning;
    _scanProgress = 0.25;
    notifyListeners();

    if (_repository is RealDeviceRepository &&
        defaultTargetPlatform == TargetPlatform.android) {
      final volsRes = await _nativeBridge.getVolumes();
      _scanProgress = 0.55;
      notifyListeners();

      final sweep = await _nativeBridge.runOneTapSweep(
        exclusionsByModule: {
          'systemCleaner': exclusionsFor('systemCleaner'),
          'corpseFinder': exclusionsFor('corpseFinder'),
          'appCleaner': exclusionsFor('appCleaner'),
        },
        customRules: _customRules,
      );
      if (sweep.supported && volsRes.supported && volsRes.data.isNotEmpty) {
        final sData = sweep.data;
        final junk = ((sData['junkItems'] as List<dynamic>?) ?? const [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        final corpses = ((sData['corpseFolders'] as List<dynamic>?) ?? const [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        final caches = ((sData['appCaches'] as List<dynamic>?) ?? const [])
            .whereType<Map>()
            .map((m) => AppCacheEntry.fromMap(m))
            .toList();
        syncWithLiveDevice(
          volumes: volsRes.data,
          junkItems: junk,
          corpseFolders: corpses,
          appCaches: caches,
        );
        _scanPhase = ScanPhase.ready;
        _scanProgress = 1.0;
        final mb = currentDevice.reclaimableMb;
        _lastToastMessage = currentDevice.items.isEmpty
            ? 'Scan complete - nothing safe to clean right now.'
            : 'Found ${currentDevice.items.length} items (${formatBytes(mb)})';
        notifyListeners();
        return;
      }

      _scanPhase = ScanPhase.idle;
      _scanProgress = 0.0;
      _lastToastMessage =
          'Could not read device storage. Grant permissions and try again.';
      notifyListeners();
      return;
    }

    await Future<void>.delayed(const Duration(milliseconds: 180));

    final idx = _devices.indexWhere((d) => d.id == currentDevice.id);
    if (idx != -1) {
      final rng = Random();
      final bumpedBars = List<double>.generate(
        8,
        (i) => (0.32 + rng.nextDouble() * 0.62).clamp(0.25, 0.96),
      );
      _devices[idx] = _devices[idx].copyWith(
        lastScanLabel: 'Just now',
        weeklyBars: bumpedBars,
      );
    }

    _scanPhase = ScanPhase.ready;
    _scanProgress = 1.0;
    final mb = currentDevice.reclaimableMb;
    _lastToastMessage =
        'Found ${mb >= 1024 ? "${(mb / 1024).toStringAsFixed(2)} GB" : "$mb MB"} reclaimable on ${currentDevice.name}';
    notifyListeners();
  }

  Future<void> cleanSelectedItems() async {
    final selectedItems = currentDevice.items
        .where(
          (i) =>
              !i.cleaned &&
              i.selected &&
              !isPathProtected(i.path, moduleId: 'systemCleaner'),
        )
        .toList();
    if (selectedItems.isEmpty || _scanPhase == ScanPhase.cleaning) return;

    _scanPhase = ScanPhase.cleaning;
    _scanProgress = 0.5;
    notifyListeners();

    if (_repository is RealDeviceRepository &&
        defaultTargetPlatform == TargetPlatform.android) {
      final paths = selectedItems
          .map((i) => i.path)
          .where((p) => p.isNotEmpty && !p.startsWith('app://'))
          .toList();
      if (paths.isEmpty) {
        _scanPhase = ScanPhase.idle;
        _scanProgress = 0.0;
        _lastToastMessage =
            'Selected items require Settings or Shizuku to clear.';
        notifyListeners();
        return;
      }

      final activeExclusions = exclusionsFor('systemCleaner');
      final mediaPaths = paths.where(isLikelyMediaPath).toList();
      final nonMediaPaths = paths.where((p) => !isLikelyMediaPath(p)).toList();

      final removedSet = <String>{};
      var trashedCount = 0;
      var skippedMediaCount = 0;
      if (mediaPaths.isNotEmpty) {
        final trashRes = await _nativeBridge.trashMediaByPathsDetailed(
          mediaPaths,
          exclusions: activeExclusions,
        );
        if (trashRes.ok && trashRes.trashedPaths.isNotEmpty) {
          removedSet.addAll(trashRes.trashedPaths);
          trashedCount = trashRes.trashedCount;
          skippedMediaCount = trashRes.skippedPaths.length;
        } else {
          // Never fall back to permanent deletion if Trash was cancelled or failed.
          skippedMediaCount = mediaPaths.length;
        }
      }

      DeleteResult delRes = const DeleteResult();
      if (nonMediaPaths.isNotEmpty) {
        delRes = await _nativeBridge.deleteFiles(
          paths: nonMediaPaths,
          exclusions: activeExclusions,
        );
        removedSet.addAll(delRes.deletedPaths);
      }

      final freedMb = (delRes.freedBytes / (1024 * 1024)).round();

      final idx = _devices.indexWhere((d) => d.id == currentDevice.id);
      if (idx != -1 && removedSet.isNotEmpty) {
        final updatedItems = _devices[idx].items.map((item) {
          if (removedSet.contains(item.path)) {
            _cleanedItemIds.add(item.id);
            return item.copyWith(cleaned: true, selected: false);
          }
          return item;
        }).toList();
        final newUsed = (_devices[idx].usedStorageGb - freedMb / 1024).clamp(
          0.0,
          _devices[idx].totalStorageGb,
        );
        _devices[idx] = _devices[idx].copyWith(
          items: updatedItems,
          usedStorageGb: newUsed,
          reclaimedTotalMb: _devices[idx].reclaimedTotalMb + freedMb,
          lastScanLabel: 'Cleaned just now',
        );
        final parts = <String>[];
        if (trashedCount > 0) parts.add('$trashedCount trashed');
        if (delRes.deletedCount > 0) {
          parts.add('${delRes.deletedCount} deleted');
        }
        if (delRes.failedPaths.isNotEmpty) {
          parts.add('${delRes.failedPaths.length} failed');
        }
        if (delRes.skippedProtected.isNotEmpty) {
          parts.add('${delRes.skippedProtected.length} protected');
        }
        if (skippedMediaCount > 0) {
          parts.add('$skippedMediaCount media kept');
        }
        recordReport(
          tool: 'Queue',
          itemsAffected: trashedCount + delRes.deletedCount,
          bytesFreed: delRes.freedBytes,
          summary: parts.join(', '),
        );
      }

      _scanPhase = ScanPhase.idle;
      _scanProgress = 0.0;
      if (trashedCount > 0 || delRes.deletedCount > 0) {
        final parts = <String>[];
        if (trashedCount > 0) {
          parts.add(
            'Moved $trashedCount ${trashedCount == 1 ? 'media file' : 'media files'} to Trash',
          );
        }
        if (delRes.deletedCount > 0) {
          parts.add(
            'Deleted ${delRes.deletedCount} ${delRes.deletedCount == 1 ? 'file' : 'files'} (${formatExactBytes(delRes.freedBytes)})',
          );
        }
        if (skippedMediaCount > 0) {
          parts.add('$skippedMediaCount media skipped');
        }
        if (delRes.failedPaths.isNotEmpty) {
          parts.add('${delRes.failedPaths.length} failed');
        }
        _lastToastMessage = parts.join(' · ');
      } else if (skippedMediaCount > 0 && nonMediaPaths.isEmpty) {
        _lastToastMessage =
            'Trash cancelled or unavailable for $skippedMediaCount selected media ${skippedMediaCount == 1 ? 'file' : 'files'}.';
      } else {
        _lastToastMessage =
            'No files removed (${delRes.failedPaths.length + skippedMediaCount} skipped or blocked).';
      }
      _lastCleanupOutcome = CleanupOutcome(
        deleted: delRes.deletedCount,
        trashed: trashedCount,
        skipped: skippedMediaCount + delRes.skippedProtected.length,
        failed: delRes.failedPaths.length,
        bytesFreed: delRes.freedBytes,
      );
      await _persistState();
      notifyListeners();
      return;
    }

    final selectedMb = selectedItems.fold<int>(0, (s, i) => s + i.sizeMb);
    await Future<void>.delayed(const Duration(milliseconds: 120));

    final idx = _devices.indexWhere((d) => d.id == currentDevice.id);
    if (idx != -1) {
      final updatedItems = _devices[idx].items.map((item) {
        if (!item.cleaned &&
            item.selected &&
            !isPathProtected(item.path, moduleId: 'systemCleaner')) {
          _cleanedItemIds.add(item.id);
          return item.copyWith(cleaned: true, selected: false);
        }
        return item;
      }).toList();

      final reclaimedGb = selectedMb / 1024;
      final newUsed = (_devices[idx].usedStorageGb - reclaimedGb).clamp(
        0.0,
        _devices[idx].totalStorageGb,
      );

      _devices[idx] = _devices[idx].copyWith(
        items: updatedItems,
        usedStorageGb: newUsed,
        reclaimedTotalMb: _devices[idx].reclaimedTotalMb + selectedMb,
        lastScanLabel: 'Cleaned just now',
        trendPercent: (_devices[idx].trendPercent + 0.42).clamp(0.0, 99.0),
      );
    }

    _scanPhase = ScanPhase.idle;
    _scanProgress = 0.0;
    _lastCleanupOutcome = CleanupOutcome(
      deleted: selectedItems.length,
      trashed: 0,
      skipped: 0,
      failed: 0,
      bytesFreed: selectedMb * 1024 * 1024,
    );
    _lastToastMessage =
        'Freed ${selectedMb >= 1024 ? "${(selectedMb / 1024).toStringAsFixed(2)} GB" : "$selectedMb MB"} safely';
    await _persistState();
    notifyListeners();
  }

  void toggleScheduleExpanded(String taskId) {
    _schedules = _schedules.map((task) {
      if (task.id == taskId) {
        return task.copyWith(expanded: !task.expanded);
      }
      return task;
    }).toList();
    notifyListeners();
  }

  void cycleScheduleStatus(String taskId) {
    _schedules = _schedules.map((task) {
      if (task.id == taskId) {
        final next = TaskStatus
            .values[(task.status.index + 1) % TaskStatus.values.length];
        return task.copyWith(status: next);
      }
      return task;
    }).toList();
    _persistState();
    notifyListeners();
  }

  void addScheduleTask({
    required String title,
    required String description,
    required int startHour,
    required List<CleanupCategoryId> categories,
  }) {
    final endHour = (startHour + 1).clamp(1, 23);
    String fmt(int hour) {
      final suffix = hour >= 12 ? 'PM' : 'AM';
      final h12 = hour % 12 == 0 ? 12 : hour % 12;
      return '${h12.toString().padLeft(2, '0')}:00 $suffix';
    }

    final newTask = ScheduleTask(
      id: 'sch_${DateTime.now().millisecondsSinceEpoch}',
      deviceId: currentDevice.id,
      title: title.trim().isEmpty ? 'Auto storage sweep' : title.trim(),
      description: description.trim().isEmpty
          ? 'Scheduled cleanup for ${currentDevice.name}.'
          : description.trim(),
      dayIndex: _selectedDayIndex,
      startHour: startHour,
      endHour: endHour,
      timeRange: '${fmt(startHour)} - ${fmt(endHour)}',
      status: TaskStatus.upcoming,
      categories: categories.isEmpty ? [CleanupCategoryId.cache] : categories,
      expanded: true,
    );

    _schedules = [..._schedules, newTask];
    _lastToastMessage = 'Scheduled "${newTask.title}"';
    _persistState();
    notifyListeners();
  }

  void removeScheduleTask(String taskId) {
    final before = _schedules.length;
    _schedules = _schedules.where((task) => task.id != taskId).toList();
    if (_schedules.length < before) {
      _lastToastMessage = 'Schedule removed';
      _persistState();
      notifyListeners();
    }
  }

  void addDeviceProfile({
    required String name,
    required DeviceType type,
    required double totalStorageGb,
  }) {
    final newId = 'dev_${DateTime.now().millisecondsSinceEpoch}';
    final profile = DeviceProfile(
      id: newId,
      name: name.trim().isEmpty ? 'New ${type.label}' : name.trim(),
      type: type,
      totalStorageGb: totalStorageGb,
      usedStorageGb: 0.0,
      lastScanLabel: 'Not scanned yet',
      reclaimedTotalMb: 0,
      weeklyBars: const [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
      trendPercent: 0.0,
      items: const [],
    );

    _devices = [..._devices, profile];
    _selectedDeviceId = newId;
    _lastToastMessage = 'Added ${profile.name}';
    _persistState();
    notifyListeners();
  }

  Future<void> resetDemoData() async {
    _devices = _repository.loadInitialDevices();
    _schedules = _repository.loadInitialSchedules();
    _exclusions = List<ExclusionRule>.from(_defaultExclusions);
    _selectedDeviceId = _devices.first.id;
    _cleanedItemIds.clear();
    _selectedCategoryFilter = null;
    _searchQuery = '';
    _scanPhase = ScanPhase.idle;
    _lastToastMessage = 'Demo data restored';
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    notifyListeners();
  }

  Future<void> _restoreState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDevice = prefs.getString(_prefsKeySelectedDevice);
      if (savedDevice != null && _devices.any((d) => d.id == savedDevice)) {
        _selectedDeviceId = savedDevice;
      }
      _autoCleanEnabled = prefs.getBool(_prefsKeyAutoClean) ?? false;
      _safeModeEnabled = prefs.getBool(_prefsKeySafeMode) ?? true;
      _onboardingDone = prefs.getBool(_prefsKeyOnboardingDone) ?? false;
      _themeModePreference = prefs.getString(_prefsKeyThemeMode) ?? 'system';
      _featureTourSeen = prefs.getBool(_prefsKeyFeatureTourSeen) ?? false;
      _onboardingLoaded = true;

      final savedExclusions = prefs.getString(_prefsKeyExclusions);
      if (savedExclusions != null && savedExclusions.isNotEmpty) {
        final decoded = jsonDecode(savedExclusions) as List<dynamic>;
        _exclusions = decoded
            .map((e) => ExclusionRule.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final savedCleaned = prefs.getStringList(_prefsKeyCleanedIds);
      if (savedCleaned != null && savedCleaned.isNotEmpty) {
        _cleanedItemIds.addAll(savedCleaned);
        _devices = _devices.map((device) {
          final updatedItems = device.items.map((item) {
            if (_cleanedItemIds.contains(item.id)) {
              return item.copyWith(cleaned: true, selected: false);
            }
            return item;
          }).toList();
          return device.copyWith(items: updatedItems);
        }).toList();
      }

      final savedSchedules = prefs.getString(_prefsKeySchedules);
      if (savedSchedules != null && savedSchedules.isNotEmpty) {
        final decoded = jsonDecode(savedSchedules) as List<dynamic>;
        _schedules = decoded
            .map((e) => ScheduleTask.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final savedCustomRules = prefs.getString(_prefsKeyCustomRules);
      if (savedCustomRules != null && savedCustomRules.isNotEmpty) {
        final decoded = jsonDecode(savedCustomRules) as List<dynamic>;
        _customRules = decoded
            .map((e) => CustomCleanerRule.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final savedReports = prefs.getString(_prefsKeyReports);
      if (savedReports != null && savedReports.isNotEmpty) {
        final decoded = jsonDecode(savedReports) as List<dynamic>;
        _reports = decoded
            .map((e) => CleaningReport.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final savedSwiper = prefs.getString(_prefsKeySwiperSessions);
      if (savedSwiper != null && savedSwiper.isNotEmpty) {
        final decoded = jsonDecode(savedSwiper) as List<dynamic>;
        _swiperSessions = decoded
            .map((e) => SwiperSessionRecord.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final savedSnapshots = prefs.getString(_prefsKeySpaceSnapshots);
      if (savedSnapshots != null && savedSnapshots.isNotEmpty) {
        final decoded = jsonDecode(savedSnapshots) as List<dynamic>;
        _spaceSnapshots = decoded
            .map((e) => SpaceSnapshot.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      _lastScanTimeMs = prefs.getInt(_prefsKeyLastScanTimeMs) ?? 0;
      final savedScanItems = prefs.getString(_prefsKeyLastScanItems);
      if (savedScanItems != null && savedScanItems.isNotEmpty) {
        final decoded = jsonDecode(savedScanItems) as List<dynamic>;
        final restoredItems = decoded
            .whereType<Map<String, dynamic>>()
            .map(CleanupItem.fromJson)
            .where((item) => item.id.isNotEmpty && item.path.isNotEmpty)
            .toList();
        final liveIdx = _devices.indexWhere((d) => d.id == 'dev_live_android');
        if (liveIdx >= 0 && restoredItems.isNotEmpty) {
          final ageLabel = _formatScanAge(_lastScanTimeMs);
          _devices = [
            for (var i = 0; i < _devices.length; i++)
              i == liveIdx
                  ? _devices[i].copyWith(
                      items: restoredItems,
                      lastScanLabel: ageLabel,
                    )
                  : _devices[i],
          ];
        }
      }
      notifyListeners();
    } catch (_) {
      _onboardingLoaded = true;
      notifyListeners();
    }
  }

  String _formatScanAge(int timestampMs) {
    if (timestampMs <= 0) return 'Not scanned yet';
    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(timestampMs),
    );
    if (diff.inMinutes < 2) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return 'Re-scan (${diff.inDays}d ago)';
  }

  Future<void> _persistState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKeySelectedDevice, _selectedDeviceId);
      await prefs.setBool(_prefsKeyAutoClean, _autoCleanEnabled);
      await prefs.setBool(_prefsKeySafeMode, _safeModeEnabled);
      await prefs.setStringList(_prefsKeyCleanedIds, _cleanedItemIds.toList());
      await prefs.setInt(_prefsKeyLastScanTimeMs, _lastScanTimeMs);
      final liveIdx = _devices.indexWhere((d) => d.id == 'dev_live_android');
      if (liveIdx >= 0 && _lastScanTimeMs > 0) {
        final itemsToSave = _devices[liveIdx].items
            .where((i) => !i.cleaned)
            .take(300)
            .toList();
        await prefs.setString(
          _prefsKeyLastScanItems,
          jsonEncode(itemsToSave.map((i) => i.toFullJson()).toList()),
        );
      }
      await prefs.setString(
        _prefsKeyExclusions,
        jsonEncode(_exclusions.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _prefsKeySchedules,
        jsonEncode(_schedules.map((s) => s.toJson()).toList()),
      );
      await prefs.setString(
        _prefsKeyCustomRules,
        jsonEncode(_customRules.map((r) => r.toMap()).toList()),
      );
      await prefs.setString(
        _prefsKeyReports,
        jsonEncode(_reports.map((r) => r.toJson()).toList()),
      );
      await prefs.setString(
        _prefsKeySwiperSessions,
        jsonEncode(_swiperSessions.map((s) => s.toJson()).toList()),
      );
      await prefs.setString(
        _prefsKeySpaceSnapshots,
        jsonEncode(_spaceSnapshots.map((s) => s.toJson()).toList()),
      );
    } catch (_) {
      // Non-fatal persistence failure
    }
  }
}
