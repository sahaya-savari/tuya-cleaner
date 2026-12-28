import 'package:material_ui/material_ui.dart';

enum CleanerModuleType {
  appCleaner,
  deduplicator,
  corpseFinder,
  systemCleaner,
  storageAnalyzer,
  mediaSqueeze,
}

extension CleanerModuleTypeX on CleanerModuleType {
  String get title {
    switch (this) {
      case CleanerModuleType.appCleaner:
        return 'AppCleaner';
      case CleanerModuleType.deduplicator:
        return 'Deduplicator';
      case CleanerModuleType.corpseFinder:
        return 'CorpseFinder';
      case CleanerModuleType.systemCleaner:
        return 'SystemCleaner';
      case CleanerModuleType.storageAnalyzer:
        return 'Storage Analyzer';
      case CleanerModuleType.mediaSqueeze:
        return 'Media Squeeze';
    }
  }

  String get subtitle {
    switch (this) {
      case CleanerModuleType.appCleaner:
        return 'Find app caches & clear via Shizuku or Settings';
      case CleanerModuleType.deduplicator:
        return 'Exact copies & visually similar photo groups';
      case CleanerModuleType.corpseFinder:
        return 'Leftover folders from uninstalled apps';
      case CleanerModuleType.systemCleaner:
        return 'Temp files, logs, old APKs & custom rules';
      case CleanerModuleType.storageAnalyzer:
        return 'Storage usage, media breakdown & large folders';
      case CleanerModuleType.mediaSqueeze:
        return 'Shrink large photos (WebP/HEIC) & videos safely';
    }
  }

  IconData get icon {
    switch (this) {
      case CleanerModuleType.appCleaner:
        return Icons.apps_rounded;
      case CleanerModuleType.deduplicator:
        return Icons.filter_none_rounded;
      case CleanerModuleType.corpseFinder:
        return Icons.folder_delete_rounded;
      case CleanerModuleType.systemCleaner:
        return Icons.cleaning_services_rounded;
      case CleanerModuleType.storageAnalyzer:
        return Icons.pie_chart_rounded;
      case CleanerModuleType.mediaSqueeze:
        return Icons.compress_rounded;
    }
  }
}

class DeviceCapabilities {
  const DeviceCapabilities({
    this.sdkInt = 0,
    this.release = '',
    this.hasUsageAccess = false,
    this.hasAllFilesAccess = false,
    this.scopedStorageActive = false,
    this.androidDataRestricted = false,
    this.shizukuInstalled = false,
    this.shizukuRunning = false,
    this.shizukuPermissionGranted = false,
    this.shizukuServiceBound = false,
    this.rootBinaryPresent = false,
    this.uninstallWatcherEnabled = false,
    this.accessibilityEnabled = false,
    this.hasMediaPermission = false,
    this.hasNotificationPermission = false,
    this.deviceModel = '',
    this.safUris = const [],
  });

  final int sdkInt;
  final String release;
  final bool hasUsageAccess;
  final bool hasAllFilesAccess;
  final bool scopedStorageActive;
  final bool androidDataRestricted;
  final bool shizukuInstalled;
  final bool shizukuRunning;
  final bool shizukuPermissionGranted;
  final bool shizukuServiceBound;
  final bool rootBinaryPresent;
  final bool uninstallWatcherEnabled;
  final bool accessibilityEnabled;
  final bool hasMediaPermission;
  final bool hasNotificationPermission;
  final String deviceModel;
  final List<String> safUris;

  factory DeviceCapabilities.fromMap(Map<dynamic, dynamic> map) {
    return DeviceCapabilities(
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
      release: (map['release'] as String?) ?? '',
      hasUsageAccess: (map['hasUsageAccess'] as bool?) ?? false,
      hasAllFilesAccess: (map['hasAllFilesAccess'] as bool?) ?? false,
      scopedStorageActive: (map['scopedStorageActive'] as bool?) ?? false,
      androidDataRestricted: (map['androidDataRestricted'] as bool?) ?? false,
      shizukuInstalled: (map['shizukuInstalled'] as bool?) ?? false,
      shizukuRunning: (map['shizukuRunning'] as bool?) ?? false,
      shizukuPermissionGranted:
          (map['shizukuPermissionGranted'] as bool?) ?? false,
      shizukuServiceBound: (map['shizukuServiceBound'] as bool?) ?? false,
      rootBinaryPresent: (map['rootBinaryPresent'] as bool?) ?? false,
      uninstallWatcherEnabled:
          (map['uninstallWatcherEnabled'] as bool?) ?? false,
      accessibilityEnabled: (map['accessibilityEnabled'] as bool?) ?? false,
      hasMediaPermission: (map['hasMediaPermission'] as bool?) ?? false,
      hasNotificationPermission:
          (map['hasNotificationPermission'] as bool?) ?? false,
      deviceModel: (map['deviceModel'] as String?) ?? '',
      safUris: ((map['safUris'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class StorageVolumeInfo {
  const StorageVolumeInfo({
    required this.name,
    required this.path,
    required this.totalBytes,
    required this.usedBytes,
    required this.freeBytes,
    required this.isRemovable,
    this.directAccessAvailable = true,
  });

  final String name;
  final String path;
  final int totalBytes;
  final int usedBytes;
  final int freeBytes;
  final bool isRemovable;
  final bool directAccessAvailable;

  double get usedRatio =>
      totalBytes > 0 ? (usedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;

  factory StorageVolumeInfo.fromMap(Map<dynamic, dynamic> map) {
    return StorageVolumeInfo(
      name: (map['name'] as String?) ?? 'Storage',
      path: (map['path'] as String?) ?? '',
      totalBytes: (map['totalBytes'] as num?)?.toInt() ?? 0,
      usedBytes: (map['usedBytes'] as num?)?.toInt() ?? 0,
      freeBytes: (map['freeBytes'] as num?)?.toInt() ?? 0,
      isRemovable: (map['isRemovable'] as bool?) ?? false,
      directAccessAvailable: (map['directAccessAvailable'] as bool?) ?? true,
    );
  }
}

class MediaBreakdownItem {
  const MediaBreakdownItem({
    required this.category,
    required this.count,
    required this.totalBytes,
  });

  final String category;
  final int count;
  final int totalBytes;

  factory MediaBreakdownItem.fromMap(Map<dynamic, dynamic> map) {
    return MediaBreakdownItem(
      category: (map['category'] as String?) ?? 'Other',
      count: (map['count'] as num?)?.toInt() ?? 0,
      totalBytes: (map['totalBytes'] as num?)?.toInt() ?? 0,
    );
  }
}

class DirectoryEntry {
  const DirectoryEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.sizeBytes,
    this.lastModifiedMs = 0,
  });

  final String name;
  final String path;
  final bool isDirectory;
  final int sizeBytes;
  final int lastModifiedMs;

  factory DirectoryEntry.fromMap(Map<dynamic, dynamic> map) {
    return DirectoryEntry(
      name: (map['name'] as String?) ?? '',
      path: (map['path'] as String?) ?? '',
      isDirectory: (map['isDirectory'] as bool?) ?? false,
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      lastModifiedMs: (map['lastModifiedMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class DuplicateProgress {
  const DuplicateProgress({
    this.stage = 'idle',
    this.processed = 0,
    this.total = -1,
    this.elapsedMs = 0,
    this.cancelled = false,
  });

  final String stage;
  final int processed;
  final int total;
  final int elapsedMs;
  final bool cancelled;

  String get stageLabel {
    switch (stage) {
      case 'discovering':
        return 'Finding files…';
      case 'quick_hash':
        return 'Quick-checking candidates…';
      case 'full_hash':
        return 'Comparing file contents…';
      case 'grouping':
        return 'Grouping matches…';
      case 'cancelled':
        return 'Scan cancelled';
      case 'done':
        return 'Scan complete';
      default:
        return 'Preparing scan…';
    }
  }

  double? get fraction => (total > 0 && processed >= 0)
      ? (processed / total).clamp(0.0, 1.0)
      : null;

  factory DuplicateProgress.fromMap(Map<dynamic, dynamic> map) {
    return DuplicateProgress(
      stage: (map['stage'] as String?) ?? 'discovering',
      processed: (map['processed'] as num?)?.toInt() ?? 0,
      total: (map['total'] as num?)?.toInt() ?? -1,
      elapsedMs: (map['elapsedMs'] as num?)?.toInt() ?? 0,
      cancelled: (map['cancelled'] as bool?) ?? false,
    );
  }
}

class DuplicateGroup {
  const DuplicateGroup({
    required this.hash,
    required this.sizeBytes,
    required this.paths,
    this.isSimilar = false,
    this.fileMeta = const {},
  });

  final String hash;
  final int sizeBytes;
  final List<String> paths;
  final bool isSimilar;
  final Map<String, Map<String, int>> fileMeta;

  /// Never counts the last remaining copy as reclaimable.
  int get reclaimableBytes =>
      paths.length > 1 ? sizeBytes * (paths.length - 1) : 0;

  /// Hard safety invariant: always preserves at least one copy.
  List<String> safeAutoSelectPaths({
    bool keepNewest = false,
    String policy = 'keep_oldest',
    String preferredFolder = '',
  }) {
    if (paths.length <= 1) return const [];
    if (isSimilar) {
      return const []; // Similar photos always require manual review.
    }
    final keepIndex = pickKeepIndex(
      keepNewest: keepNewest,
      policy: policy,
      preferredFolder: preferredFolder,
    );
    return [
      for (var i = 0; i < paths.length; i++)
        if (i != keepIndex) paths[i],
    ];
  }

  int pickKeepIndex({
    bool keepNewest = false,
    String policy = 'keep_oldest',
    String preferredFolder = '',
  }) {
    if (paths.isEmpty) return 0;
    final effective = keepNewest ? 'keep_newest' : policy;
    switch (effective) {
      case 'keep_newest':
      case 'keep_oldest':
        final dated = [
          for (var i = 0; i < paths.length; i++)
            if ((fileMeta[paths[i]]?['lastModifiedMs'] ?? 0) > 0) i,
        ];
        if (dated.isNotEmpty) {
          dated.sort((a, b) {
            final aTime = fileMeta[paths[a]]!['lastModifiedMs']!;
            final bTime = fileMeta[paths[b]]!['lastModifiedMs']!;
            return aTime.compareTo(bTime);
          });
          return effective == 'keep_newest' ? dated.last : dated.first;
        }
        return effective == 'keep_newest' ? paths.length - 1 : 0;
      case 'keep_shortest':
        var best = 0;
        for (var i = 1; i < paths.length; i++) {
          if (paths[i].length < paths[best].length) best = i;
        }
        return best;
      case 'preferred_folder':
        final needle = preferredFolder.trim().toLowerCase();
        if (needle.isNotEmpty) {
          final idx = paths.indexWhere((p) => p.toLowerCase().contains(needle));
          if (idx >= 0) return idx;
        }
        return 0;
      case 'keep_primary_storage':
        final primaryIndex = paths.indexWhere((path) {
          final normalized = path.replaceAll('\\', '/').toLowerCase();
          return normalized.startsWith('/storage/emulated/0/') ||
              normalized.startsWith('/sdcard/');
        });
        return primaryIndex >= 0 ? primaryIndex : 0;
      default:
        return 0;
    }
  }

  factory DuplicateGroup.fromMap(Map<dynamic, dynamic> map) {
    final rawMeta = map['fileMeta'];
    final parsedMeta = <String, Map<String, int>>{};
    if (rawMeta is Map) {
      for (final entry in rawMeta.entries) {
        final key = entry.key.toString();
        final val = entry.value;
        if (val is Map) {
          parsedMeta[key] = {
            'sizeBytes': (val['sizeBytes'] as num?)?.toInt() ?? 0,
            'lastModifiedMs': (val['lastModifiedMs'] as num?)?.toInt() ?? 0,
          };
        }
      }
    }
    return DuplicateGroup(
      hash: (map['hash'] as String?) ?? '',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      paths: ((map['paths'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      isSimilar: (map['isSimilar'] as bool?) ?? false,
      fileMeta: parsedMeta,
    );
  }
}

class AppCacheEntry {
  const AppCacheEntry({
    required this.packageName,
    required this.appLabel,
    required this.cacheBytes,
    required this.dataBytes,
    this.cleanablePath = '',
    this.cleanablePaths = const [],
    this.cleanableBytes = 0,
    this.source = 'storage_stats',
  });

  final String packageName;
  final String appLabel;
  final int cacheBytes;
  final int dataBytes;
  final String cleanablePath;
  final List<String> cleanablePaths;
  final int cleanableBytes;
  final String source;

  List<String> get directCachePaths => cleanablePaths.isNotEmpty
      ? cleanablePaths
      : cleanablePath.isEmpty
      ? const []
      : [cleanablePath];

  bool get canCleanDirectly => directCachePaths.isNotEmpty;

  factory AppCacheEntry.fromMap(Map<dynamic, dynamic> map) {
    return AppCacheEntry(
      packageName: (map['packageName'] as String?) ?? '',
      appLabel: (map['appLabel'] as String?) ?? '',
      cacheBytes: (map['cacheBytes'] as num?)?.toInt() ?? 0,
      dataBytes: (map['dataBytes'] as num?)?.toInt() ?? 0,
      cleanablePath: (map['cleanablePath'] as String?) ?? '',
      cleanablePaths: ((map['cleanablePaths'] as List<dynamic>?) ?? const [])
          .whereType<String>()
          .toList(),
      cleanableBytes: (map['cleanableBytes'] as num?)?.toInt() ?? 0,
      source: (map['source'] as String?) ?? 'storage_stats',
    );
  }
}

class AppCacheScanProgress {
  const AppCacheScanProgress({
    this.stage = 'starting',
    this.checkedPackages = 0,
    this.totalPackages = 0,
    this.elapsedMs = 0,
  });

  final String stage;
  final int checkedPackages;
  final int totalPackages;
  final int elapsedMs;

  double? get fraction {
    if (stage != 'checking' || totalPackages <= 0) return null;
    return (checkedPackages / totalPackages).clamp(0.0, 1.0).toDouble();
  }

  factory AppCacheScanProgress.fromMap(Map<dynamic, dynamic> map) {
    return AppCacheScanProgress(
      stage: (map['stage'] as String?) ?? 'starting',
      checkedPackages: (map['checkedPackages'] as num?)?.toInt() ?? 0,
      totalPackages: (map['totalPackages'] as num?)?.toInt() ?? 0,
      elapsedMs: (map['elapsedMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class InstalledAppInfo {
  const InstalledAppInfo({
    required this.packageName,
    required this.appLabel,
    required this.versionName,
    required this.isSystem,
    this.isEnabled = true,
    required this.isArchived,
    required this.appBytes,
    required this.dataBytes,
    required this.cacheBytes,
    required this.lastTimeUsedMs,
    required this.apkSizeBytes,
  });

  final String packageName;
  final String appLabel;
  final String versionName;
  final bool isSystem;
  final bool isEnabled;
  final bool isArchived;
  final int appBytes;
  final int dataBytes;
  final int cacheBytes;
  final int lastTimeUsedMs;
  final int apkSizeBytes;

  int get totalBytes => appBytes + dataBytes;

  factory InstalledAppInfo.fromMap(Map<dynamic, dynamic> map) {
    return InstalledAppInfo(
      packageName: (map['packageName'] as String?) ?? '',
      appLabel: (map['appLabel'] as String?) ?? '',
      versionName: (map['versionName'] as String?) ?? '',
      isSystem: (map['isSystem'] as bool?) ?? false,
      isEnabled: (map['isEnabled'] as bool?) ?? true,
      isArchived: (map['isArchived'] as bool?) ?? false,
      appBytes: (map['appBytes'] as num?)?.toInt() ?? 0,
      dataBytes: (map['dataBytes'] as num?)?.toInt() ?? 0,
      cacheBytes: (map['cacheBytes'] as num?)?.toInt() ?? 0,
      lastTimeUsedMs: (map['lastTimeUsedMs'] as num?)?.toInt() ?? 0,
      apkSizeBytes: (map['apkSizeBytes'] as num?)?.toInt() ?? 0,
    );
  }
}

class DeleteResult {
  const DeleteResult({
    this.deletedCount = 0,
    this.freedBytes = 0,
    this.deletedPaths = const [],
    this.failedPaths = const [],
    this.skippedProtected = const [],
    this.skippedChanged = const [],
  });

  final int deletedCount;
  final int freedBytes;
  final List<String> deletedPaths;
  final List<String> failedPaths;
  final List<String> skippedProtected;
  final List<String> skippedChanged;

  factory DeleteResult.fromMap(Map<dynamic, dynamic> map) {
    return DeleteResult(
      deletedCount: (map['deletedCount'] as num?)?.toInt() ?? 0,
      freedBytes: (map['freedBytes'] as num?)?.toInt() ?? 0,
      deletedPaths: ((map['deletedPaths'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      failedPaths: ((map['failedPaths'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      skippedProtected:
          ((map['skippedProtected'] as List<dynamic>?) ?? const [])
              .map((e) => e.toString())
              .toList(),
      skippedChanged: ((map['skippedChanged'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class TrashResult {
  const TrashResult({
    this.ok = false,
    this.trashedCount = 0,
    this.trashedPaths = const [],
    this.skippedPaths = const [],
  });

  final bool ok;
  final int trashedCount;
  final List<String> trashedPaths;
  final List<String> skippedPaths;

  factory TrashResult.fromMap(Map<dynamic, dynamic> map) {
    return TrashResult(
      ok: (map['ok'] as bool?) ?? false,
      trashedCount: (map['trashedCount'] as num?)?.toInt() ?? 0,
      trashedPaths: ((map['trashedPaths'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      skippedPaths: ((map['skippedPaths'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class SqueezeResult {
  const SqueezeResult({
    required this.success,
    required this.originalBytes,
    required this.compressedBytes,
    this.outputPath,
    this.originalPath,
    this.exifPreserved = true,
    this.needsTrashOriginal = false,
    this.reason,
  });

  final bool success;
  final int originalBytes;
  final int compressedBytes;
  final String? outputPath;
  final String? originalPath;
  final bool exifPreserved;
  final bool needsTrashOriginal;
  final String? reason;

  int get savedBytes => success && originalBytes > compressedBytes
      ? originalBytes - compressedBytes
      : 0;

  factory SqueezeResult.fromMap(Map<dynamic, dynamic> map) {
    return SqueezeResult(
      success: (map['success'] as bool?) ?? false,
      originalBytes: (map['originalBytes'] as num?)?.toInt() ?? 0,
      compressedBytes: (map['compressedBytes'] as num?)?.toInt() ?? 0,
      outputPath: map['outputPath'] as String?,
      originalPath: map['originalPath'] as String?,
      exifPreserved: (map['exifPreserved'] as bool?) ?? true,
      needsTrashOriginal: (map['needsTrashOriginal'] as bool?) ?? false,
      reason: map['reason'] as String?,
    );
  }
}

class CustomCleanerRule {
  const CustomCleanerRule({
    required this.id,
    required this.name,
    this.extensions = const [],
    this.nameContains = '',
    this.namePattern = '',
    this.namePatternMode = 'contains',
    this.targetType = 'files',
    this.minSizeBytes = 0,
    this.minAgeDays = 0,
    this.enabled = true,
  });

  final String id;
  final String name;
  final List<String> extensions;
  final String nameContains;
  final String namePattern;
  final String namePatternMode;
  final String targetType;
  final int minSizeBytes;
  final int minAgeDays;
  final bool enabled;

  bool get isValid =>
      name.trim().isNotEmpty &&
      (extensions.any((e) => e.trim().isNotEmpty) ||
          nameContains.trim().isNotEmpty ||
          namePattern.trim().isNotEmpty);

  CustomCleanerRule copyWith({
    bool? enabled,
    String? name,
    List<String>? extensions,
    String? nameContains,
    String? namePattern,
    String? namePatternMode,
    String? targetType,
    int? minSizeBytes,
    int? minAgeDays,
  }) {
    return CustomCleanerRule(
      id: id,
      name: name ?? this.name,
      extensions: extensions ?? this.extensions,
      nameContains: nameContains ?? this.nameContains,
      namePattern: namePattern ?? this.namePattern,
      namePatternMode: namePatternMode ?? this.namePatternMode,
      targetType: targetType ?? this.targetType,
      minSizeBytes: minSizeBytes ?? this.minSizeBytes,
      minAgeDays: minAgeDays ?? this.minAgeDays,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'extensions': extensions,
    'nameContains': nameContains,
    'namePattern': namePattern,
    'namePatternMode': namePatternMode,
    'targetType': targetType,
    'minSizeBytes': minSizeBytes,
    'minAgeDays': minAgeDays,
    'enabled': enabled,
  };

  factory CustomCleanerRule.fromJson(Map<String, dynamic> json) {
    return CustomCleanerRule(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Custom Rule',
      extensions: ((json['extensions'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      nameContains: (json['nameContains'] as String?) ?? '',
      namePattern: (json['namePattern'] as String?) ?? '',
      namePatternMode: (json['namePatternMode'] as String?) ?? 'contains',
      targetType: (json['targetType'] as String?) ?? 'files',
      minSizeBytes: (json['minSizeBytes'] as num?)?.toInt() ?? 0,
      minAgeDays: (json['minAgeDays'] as num?)?.toInt() ?? 0,
      enabled: (json['enabled'] as bool?) ?? true,
    );
  }
}

class SwiperCandidate {
  const SwiperCandidate({
    required this.uri,
    required this.name,
    required this.path,
    required this.sizeBytes,
    required this.modifiedMs,
    required this.mimeType,
  });

  final String uri;
  final String name;
  final String path;
  final int sizeBytes;
  final int modifiedMs;
  final String mimeType;

  bool get isVideo => mimeType.startsWith('video/');

  factory SwiperCandidate.fromMap(Map<dynamic, dynamic> map) {
    return SwiperCandidate(
      uri: (map['uri'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      path: (map['path'] as String?) ?? '',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      modifiedMs: (map['modifiedMs'] as num?)?.toInt() ?? 0,
      mimeType: (map['mimeType'] as String?) ?? '',
    );
  }
}

class SwiperSessionRecord {
  const SwiperSessionRecord({
    required this.id,
    required this.label,
    required this.totalItems,
    required this.currentIndex,
    required this.keptCount,
    required this.trashedCount,
    required this.createdAtMs,
    this.trashedUris = const [],
    this.items = const [],
    this.history = const [],
    this.sortOrder = 'OLDEST_FIRST',
    this.fileTypeFilter = 'ALL',
  });

  final String id;
  final String label;
  final int totalItems;
  final int currentIndex;
  final int keptCount;
  final int trashedCount;
  final int createdAtMs;
  final List<String> trashedUris;
  final List<Map<String, dynamic>> items;
  final List<bool> history;
  final String sortOrder;
  final String fileTypeFilter;

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'totalItems': totalItems,
    'currentIndex': currentIndex,
    'keptCount': keptCount,
    'trashedCount': trashedCount,
    'createdAtMs': createdAtMs,
    'trashedUris': trashedUris,
    'items': items,
    'history': history,
    'sortOrder': sortOrder,
    'fileTypeFilter': fileTypeFilter,
  };

  factory SwiperSessionRecord.fromJson(Map<String, dynamic> json) {
    return SwiperSessionRecord(
      id: (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? 'Media Triage',
      totalItems: (json['totalItems'] as num?)?.toInt() ?? 0,
      currentIndex: (json['currentIndex'] as num?)?.toInt() ?? 0,
      keptCount: (json['keptCount'] as num?)?.toInt() ?? 0,
      trashedCount: (json['trashedCount'] as num?)?.toInt() ?? 0,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      trashedUris: ((json['trashedUris'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      items: ((json['items'] as List<dynamic>?) ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(),
      history: ((json['history'] as List<dynamic>?) ?? const [])
          .map((e) => e == true)
          .toList(),
      sortOrder: (json['sortOrder'] as String?) ?? 'OLDEST_FIRST',
      fileTypeFilter: (json['fileTypeFilter'] as String?) ?? 'ALL',
    );
  }
}

class CleaningReport {
  const CleaningReport({
    required this.id,
    required this.tool,
    required this.timestampMs,
    required this.itemsAffected,
    required this.bytesFreed,
    required this.summary,
  });

  final String id;
  final String tool;
  final int timestampMs;
  final int itemsAffected;
  final int bytesFreed;
  final String summary;

  Map<String, dynamic> toJson() => {
    'id': id,
    'tool': tool,
    'timestampMs': timestampMs,
    'itemsAffected': itemsAffected,
    'bytesFreed': bytesFreed,
    'summary': summary,
  };

  factory CleaningReport.fromJson(Map<String, dynamic> json) {
    return CleaningReport(
      id: (json['id'] as String?) ?? '',
      tool: (json['tool'] as String?) ?? 'Cleaner',
      timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
      itemsAffected: (json['itemsAffected'] as num?)?.toInt() ?? 0,
      bytesFreed: (json['bytesFreed'] as num?)?.toInt() ?? 0,
      summary: (json['summary'] as String?) ?? '',
    );
  }
}

class SpaceSnapshot {
  const SpaceSnapshot({
    required this.recordedAtMs,
    required this.freeBytes,
    required this.totalBytes,
  });

  final int recordedAtMs;
  final int freeBytes;
  final int totalBytes;

  Map<String, dynamic> toJson() => {
    'recordedAtMs': recordedAtMs,
    'freeBytes': freeBytes,
    'totalBytes': totalBytes,
  };

  factory SpaceSnapshot.fromJson(Map<String, dynamic> json) {
    return SpaceSnapshot(
      recordedAtMs: (json['recordedAtMs'] as num?)?.toInt() ?? 0,
      freeBytes: (json['freeBytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
    );
  }
}

class SchedulerStatus {
  const SchedulerStatus({
    this.enabled = false,
    this.jobPending = false,
    this.intervalHours = 24,
    this.requireCharging = true,
    this.lastRunMs = 0,
    this.lastCount = 0,
    this.lastBytes = 0,
  });

  final bool enabled;
  final bool jobPending;
  final int intervalHours;
  final bool requireCharging;
  final int lastRunMs;
  final int lastCount;
  final int lastBytes;

  factory SchedulerStatus.fromMap(Map<dynamic, dynamic> map) {
    return SchedulerStatus(
      enabled: (map['enabled'] as bool?) ?? false,
      jobPending: (map['jobPending'] as bool?) ?? false,
      intervalHours: (map['intervalHours'] as num?)?.toInt() ?? 24,
      requireCharging: (map['requireCharging'] as bool?) ?? true,
      lastRunMs: (map['lastRunMs'] as num?)?.toInt() ?? 0,
      lastCount: (map['lastCount'] as num?)?.toInt() ?? 0,
      lastBytes: (map['lastBytes'] as num?)?.toInt() ?? 0,
    );
  }
}

class MediaCandidate {
  const MediaCandidate({
    required this.name,
    required this.path,
    required this.sizeBytes,
    this.modifiedMs = 0,
    this.isVideo = false,
  });

  final String name;
  final String path;
  final int sizeBytes;
  final int modifiedMs;
  final bool isVideo;

  factory MediaCandidate.fromMap(Map<dynamic, dynamic> map) {
    return MediaCandidate(
      name: (map['name'] as String?) ?? '',
      path: (map['path'] as String?) ?? '',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      modifiedMs: (map['modifiedMs'] as num?)?.toInt() ?? 0,
      isVideo: (map['isVideo'] as bool?) ?? false,
    );
  }
}

bool isMediaFilePath(String path) {
  final lower = path.toLowerCase();
  const exts = [
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.heic',
    '.heif',
    '.gif',
    '.bmp',
    '.avif',
    '.mp4',
    '.mkv',
    '.mov',
    '.webm',
    '.avi',
    '.3gp',
    '.mp3',
    '.m4a',
    '.wav',
    '.flac',
    '.ogg',
    '.opus',
    '.aac',
  ];
  return exts.any(lower.endsWith);
}

String formatExactBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const kb = 1024.0;
  const mb = kb * 1024.0;
  const gb = mb * 1024.0;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(2)} GB';
  if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(1)} MB';
  if (bytes >= kb) return '${(bytes / kb).toStringAsFixed(0)} KB';
  return '$bytes B';
}

/// Returns true only when [latest] is a strictly newer semantic version than [current].
bool isNewerVersion(String latest, String current) {
  List<int> parse(String v) => v
      .trim()
      .replaceFirst(RegExp(r'^[vV]'), '')
      .split('+')
      .first
      .split('-')
      .first
      .split('.')
      .map((e) => int.tryParse(e) ?? 0)
      .toList();
  final a = parse(latest);
  final b = parse(current);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}
