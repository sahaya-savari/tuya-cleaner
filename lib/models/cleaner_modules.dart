import 'package:flutter/material.dart';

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
        return 'Per-app cache & data stats via StorageStatsManager';
      case CleanerModuleType.deduplicator:
        return '3-stage exact duplicate scan (size → 64 KB → SHA-256)';
      case CleanerModuleType.corpseFinder:
        return 'Orphaned Android/data, obb & media folders';
      case CleanerModuleType.systemCleaner:
        return 'Temp logs, .thumbnails, old APKs & junk rules';
      case CleanerModuleType.storageAnalyzer:
        return 'Live StatFs volumes & MediaStore breakdown';
      case CleanerModuleType.mediaSqueeze:
        return 'Downsample & WebP/JPEG compression check';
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

class StorageVolumeInfo {
  const StorageVolumeInfo({
    required this.name,
    required this.path,
    required this.totalBytes,
    required this.usedBytes,
    required this.freeBytes,
    required this.isRemovable,
  });

  final String name;
  final String path;
  final int totalBytes;
  final int usedBytes;
  final int freeBytes;
  final bool isRemovable;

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

class DuplicateGroup {
  const DuplicateGroup({
    required this.hash,
    required this.sizeBytes,
    required this.paths,
  });

  final String hash;
  final int sizeBytes;
  final List<String> paths;

  /// Never counts the last remaining copy as reclaimable.
  int get reclaimableBytes =>
      paths.length > 1 ? sizeBytes * (paths.length - 1) : 0;

  factory DuplicateGroup.fromMap(Map<dynamic, dynamic> map) {
    return DuplicateGroup(
      hash: (map['hash'] as String?) ?? '',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      paths: ((map['paths'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class AppCacheEntry {
  const AppCacheEntry({
    required this.packageName,
    required this.appLabel,
    required this.cacheBytes,
    required this.dataBytes,
  });

  final String packageName;
  final String appLabel;
  final int cacheBytes;
  final int dataBytes;

  factory AppCacheEntry.fromMap(Map<dynamic, dynamic> map) {
    return AppCacheEntry(
      packageName: (map['packageName'] as String?) ?? '',
      appLabel: (map['appLabel'] as String?) ?? '',
      cacheBytes: (map['cacheBytes'] as num?)?.toInt() ?? 0,
      dataBytes: (map['dataBytes'] as num?)?.toInt() ?? 0,
    );
  }
}

class SqueezeResult {
  const SqueezeResult({
    required this.success,
    required this.originalBytes,
    required this.compressedBytes,
    this.outputPath,
    this.reason,
  });

  final bool success;
  final int originalBytes;
  final int compressedBytes;
  final String? outputPath;
  final String? reason;

  int get savedBytes =>
      success && originalBytes > compressedBytes
          ? originalBytes - compressedBytes
          : 0;

  factory SqueezeResult.fromMap(Map<dynamic, dynamic> map) {
    return SqueezeResult(
      success: (map['success'] as bool?) ?? false,
      originalBytes: (map['originalBytes'] as num?)?.toInt() ?? 0,
      compressedBytes: (map['compressedBytes'] as num?)?.toInt() ?? 0,
      outputPath: map['outputPath'] as String?,
      reason: map['reason'] as String?,
    );
  }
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
