import 'package:flutter/services.dart';

import '../models/cleaner_modules.dart';

class NativeScanResult<T> {
  const NativeScanResult({
    required this.data,
    this.supported = true,
    this.needsPermission = false,
    this.scopedStorageRestricted = false,
    this.shizukuUsed = false,
    this.message,
  });

  final T data;
  final bool supported;
  final bool needsPermission;
  final bool scopedStorageRestricted;
  final bool shizukuUsed;
  final String? message;
}

class NativeStorageBridge {
  final Map<String, Future<Uint8List?>> _contentPreviewCache = {};
  NativeStorageBridge({
    MethodChannel? channel,
    EventChannel? dedupEventChannel,
    EventChannel? appCacheEventChannel,
  }) : _channel = channel ?? const MethodChannel('com.tuya.cleaner/storage'),
       _dedupEventChannel =
           dedupEventChannel ??
           const EventChannel('com.tuya.cleaner/dedup_progress'),
       _appCacheEventChannel =
           appCacheEventChannel ??
           const EventChannel('com.tuya.cleaner/app_cache_progress');

  final MethodChannel _channel;
  final EventChannel _dedupEventChannel;
  final EventChannel _appCacheEventChannel;

  Stream<DuplicateProgress> get dedupProgressStream => _dedupEventChannel
      .receiveBroadcastStream()
      .where((e) => e is Map)
      .map((e) => DuplicateProgress.fromMap(e as Map<dynamic, dynamic>));

  Stream<AppCacheScanProgress> get appCacheProgressStream =>
      _appCacheEventChannel
          .receiveBroadcastStream()
          .where((e) => e is Map)
          .map((e) => AppCacheScanProgress.fromMap(e as Map<dynamic, dynamic>));

  Future<bool> cancelDuplicateScan() async {
    try {
      return (await _channel.invokeMethod<bool>('cancelDuplicateScan')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<NativeScanResult<DeviceCapabilities>> getCapabilities() async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getCapabilities',
      );
      if (raw == null) {
        return const NativeScanResult(data: DeviceCapabilities());
      }
      return NativeScanResult(data: DeviceCapabilities.fromMap(raw));
    } on MissingPluginException {
      return const NativeScanResult(
        data: DeviceCapabilities(),
        supported: false,
        message: 'Native Android bridge unavailable in this environment.',
      );
    } catch (e) {
      return NativeScanResult(
        data: const DeviceCapabilities(),
        message: e.toString(),
      );
    }
  }

  Future<bool> requestShizukuPermission() async {
    try {
      return (await _channel.invokeMethod<bool>('requestShizukuPermission')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openShizukuApp() async {
    try {
      return (await _channel.invokeMethod<bool>('openShizukuApp')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<NativeScanResult<List<StorageVolumeInfo>>> getVolumes() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getVolumes');
      final volumes = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(StorageVolumeInfo.fromMap)
          .toList();
      return NativeScanResult(data: volumes);
    } on MissingPluginException {
      return const NativeScanResult(
        data: [],
        supported: false,
        message:
            'Native Android bridge unavailable in this preview environment.',
      );
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<MediaBreakdownItem>>>
  getStorageBreakdown() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'getStorageBreakdown',
      );
      final items = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(MediaBreakdownItem.fromMap)
          .toList();
      return NativeScanResult(data: items);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<DirectoryEntry>>> listDirectoryEntries({
    String path = '',
    List<String> exclusions = const [],
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'listDirectoryEntries',
        {'path': path, 'exclusions': exclusions},
      );
      final entries = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(DirectoryEntry.fromMap)
          .toList();
      return NativeScanResult(data: entries);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<AppCacheEntry>>> scanAppCaches({
    List<String> exclusions = const [],
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'scanAppCaches',
        {'exclusions': exclusions},
      );
      final needsPerm = (raw?['needsPermission'] as bool?) ?? false;
      final shizukuUsed = (raw?['shizukuUsed'] as bool?) ?? false;
      final entries = ((raw?['entries'] as List<dynamic>?) ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(AppCacheEntry.fromMap)
          .toList();
      return NativeScanResult(
        data: entries,
        needsPermission: needsPerm,
        shizukuUsed: shizukuUsed,
        message: needsPerm
            ? 'Grant Usage Access or authorize Shizuku to read per-app caches.'
            : null,
      );
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<DuplicateGroup>>> scanDuplicates({
    required List<String> exclusions,
    int minSizeBytes = 102400,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('scanDuplicates', {
        'exclusions': exclusions,
        'minSizeBytes': minSizeBytes,
      });
      final groups = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(DuplicateGroup.fromMap)
          .toList();
      return NativeScanResult(data: groups);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<DuplicateGroup>>> scanSimilarPhotos({
    required List<String> exclusions,
    int maxDistance = 6,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'scanSimilarPhotos',
        {'exclusions': exclusions, 'maxDistance': maxDistance},
      );
      final groups = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(DuplicateGroup.fromMap)
          .toList();
      return NativeScanResult(data: groups);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<Map<String, dynamic>>>> scanCorpseFolders({
    required List<String> exclusions,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'scanCorpseFolders',
        {'exclusions': exclusions},
      );
      final restricted = (raw?['scopedStorageRestricted'] as bool?) ?? false;
      final installedListUnavailable =
          (raw?['installedPackageListUnavailable'] as bool?) ?? false;
      final shizukuUsed = (raw?['shizukuUsed'] as bool?) ?? false;
      final folders = ((raw?['folders'] as List<dynamic>?) ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      return NativeScanResult(
        data: folders,
        scopedStorageRestricted: restricted,
        shizukuUsed: shizukuUsed,
        message: installedListUnavailable
            ? 'Installed apps could not be verified. Leftover detection was skipped for safety.'
            : restricted
            ? 'Android Scoped Storage restricts Android/data. Authorize Shizuku for full detection.'
            : (shizukuUsed
                  ? 'Scanned Android/data, obb & media via Shizuku (no root).'
                  : null),
      );
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<Map<String, dynamic>>>> scanSystemJunk({
    required List<String> exclusions,
    List<CustomCleanerRule> customRules = const [],
    bool includeEmptyDirs = true,
    bool includeApks = true,
    bool includeTrashed = false,
    bool includeThumbnails = false,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('scanSystemJunk', {
        'exclusions': exclusions,
        'customRules': customRules.map((r) => r.toMap()).toList(),
        'includeEmptyDirs': includeEmptyDirs,
        'includeApks': includeApks,
        'includeTrashed': includeTrashed,
        'includeThumbnails': includeThumbnails,
      });
      final items = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      return NativeScanResult(data: items);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<InstalledAppInfo>>> scanInstalledApps() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'scanInstalledApps',
      );
      final apps = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(InstalledAppInfo.fromMap)
          .toList();
      return NativeScanResult(data: apps);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<Map<String, dynamic>> setUserAppEnabled(
    String packageName, {
    required bool enabled,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'setUserAppEnabled',
        {'packageName': packageName, 'enabled': enabled},
      );
      return raw == null
          ? {'ok': false, 'message': 'Empty response'}
          : Map<String, dynamic>.from(raw);
    } catch (e) {
      return {'ok': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> forceStopApp(String packageName) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'forceStopApp',
        {'packageName': packageName},
      );
      return raw != null ? Map<String, dynamic>.from(raw) : {'ok': false};
    } catch (_) {
      return {'ok': false};
    }
  }

  Future<void> uninstallApp(String packageName) async {
    try {
      await _channel.invokeMethod<bool>('uninstallApp', {
        'packageName': packageName,
      });
    } catch (_) {}
  }

  Future<Uint8List?> getInstalledAppIcon(String packageName) async {
    try {
      return await _channel.invokeMethod<Uint8List>('getInstalledAppIcon', {
        'packageName': packageName,
      });
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> getContentUriPreview(String uri) async {
    try {
      return await _channel.invokeMethod<Uint8List>('getContentUriPreview', {
        'uri': uri,
      });
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> cachedContentUriPreview(String uri) =>
      _contentPreviewCache.putIfAbsent(uri, () => getContentUriPreview(uri));

  Future<bool> exportApk(String packageName) async {
    try {
      return (await _channel.invokeMethod<bool>('exportApk', {
            'packageName': packageName,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<NativeScanResult<List<SwiperCandidate>>> listMediaForSwiper({
    String sortOrder = 'OLDEST_FIRST',
    String fileTypeFilter = 'ALL',
    int limit = 120,
    List<String> exclusions = const [],
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'listMediaForSwiper',
        {
          'sortOrder': sortOrder,
          'fileTypeFilter': fileTypeFilter,
          'limit': limit,
          'exclusions': exclusions,
        },
      );
      final items = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(SwiperCandidate.fromMap)
          .toList();
      return NativeScanResult(data: items);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<Map<String, dynamic>>>> listLargeImages({
    int minSizeBytes = 524288,
    List<String> exclusions = const [],
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'listLargeImages',
        {'minSizeBytes': minSizeBytes, 'exclusions': exclusions},
      );
      final items = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      return NativeScanResult(data: items);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<SqueezeResult> squeezeImage({
    required String path,
    int quality = 80,
    int maxDimension = 0,
    bool useWebP = true,
    bool useHeic = false,
    bool replaceOriginal = false,
    int minSavingsPercent = 10,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'squeezeImage',
        {
          'path': path,
          'quality': quality,
          'maxDimension': maxDimension,
          'useWebP': useWebP,
          'useHeic': useHeic,
          'replaceOriginal': replaceOriginal,
          'minSavingsPercent': minSavingsPercent,
        },
      );
      if (raw == null) {
        return const SqueezeResult(
          success: false,
          originalBytes: 0,
          compressedBytes: 0,
          reason: 'Empty response from native compressor.',
        );
      }
      return SqueezeResult.fromMap(raw);
    } on MissingPluginException {
      return const SqueezeResult(
        success: false,
        originalBytes: 0,
        compressedBytes: 0,
        reason: 'Available on Android device builds.',
      );
    } catch (e) {
      return SqueezeResult(
        success: false,
        originalBytes: 0,
        compressedBytes: 0,
        reason: e.toString(),
      );
    }
  }

  Future<DeleteResult> deleteFiles({
    required List<String> paths,
    required List<String> exclusions,
    bool useShizuku = true,
    Map<String, Map<String, int>>? expectedMeta,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'deleteFiles',
        {
          'paths': paths,
          'exclusions': exclusions,
          'useShizuku': useShizuku,
          if (expectedMeta != null && expectedMeta.isNotEmpty)
            'expectedMeta': expectedMeta,
        },
      );
      if (raw == null) return const DeleteResult();
      return DeleteResult.fromMap(raw);
    } catch (_) {
      return DeleteResult(failedPaths: paths);
    }
  }

  Future<bool> trashMedia(
    List<String> uris, {
    List<String> exclusions = const [],
  }) async {
    try {
      return (await _channel.invokeMethod<bool>('trashMedia', {
            'uris': uris,
            'exclusions': exclusions,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> pickSafFolder() async {
    try {
      return await _channel.invokeMethod<String>('pickSafFolder');
    } catch (_) {
      return null;
    }
  }

  Future<NativeScanResult<List<Map<String, dynamic>>>> scanSafFolder({
    required String treeUri,
    required List<String> exclusions,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('scanSafFolder', {
        'treeUri': treeUri,
        'exclusions': exclusions,
      });
      final items = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      return NativeScanResult(data: items);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<bool> scheduleSweep({
    required bool enabled,
    int intervalHours = 24,
    bool requireCharging = false,
  }) async {
    try {
      return (await _channel.invokeMethod<bool>('scheduleSweep', {
            'enabled': enabled,
            'intervalHours': intervalHours,
            'requireCharging': requireCharging,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> exportBackupJson(
    String json, {
    String fileName = 'tuya_backup.json',
  }) async {
    try {
      return (await _channel.invokeMethod<bool>('exportBackupJson', {
            'json': json,
            'fileName': fileName,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> importBackupJson() async {
    try {
      return await _channel.invokeMethod<String>('importBackupJson');
    } catch (_) {
      return null;
    }
  }

  Future<NativeScanResult<Map<String, dynamic>>> runOneTapSweep({
    required Map<String, List<String>> exclusionsByModule,
    List<CustomCleanerRule> customRules = const [],
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'runOneTapSweep',
        {
          'exclusionsByModule': exclusionsByModule,
          'customRules': customRules.map((r) => r.toMap()).toList(),
        },
      );
      if (raw == null) {
        return const NativeScanResult(data: {});
      }
      return NativeScanResult(
        data: Map<String, dynamic>.from(raw),
        shizukuUsed: (raw['shizukuUsed'] as bool?) ?? false,
      );
    } on MissingPluginException {
      return const NativeScanResult(
        data: {},
        supported: false,
        message: 'One-Tap Sweep runs on Android builds.',
      );
    } catch (e) {
      return NativeScanResult(data: const {}, message: e.toString());
    }
  }

  Future<SqueezeResult> squeezeVideo({
    required String path,
    bool replaceOriginal = false,
    int minSavingsPercent = 10,
    int qualityPercent = 55,
    int maxDimension = 1080,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'squeezeVideo',
        {
          'path': path,
          'replaceOriginal': replaceOriginal,
          'minSavingsPercent': minSavingsPercent,
          'qualityPercent': qualityPercent,
          'maxDimension': maxDimension,
        },
      );
      if (raw == null) {
        return const SqueezeResult(
          success: false,
          originalBytes: 0,
          compressedBytes: 0,
          reason: 'Empty response from video compressor.',
        );
      }
      return SqueezeResult.fromMap(raw);
    } on MissingPluginException {
      return const SqueezeResult(
        success: false,
        originalBytes: 0,
        compressedBytes: 0,
        reason: 'Available on Android device builds.',
      );
    } catch (e) {
      return SqueezeResult(
        success: false,
        originalBytes: 0,
        compressedBytes: 0,
        reason: e.toString(),
      );
    }
  }

  Future<NativeScanResult<List<Map<String, dynamic>>>> scanMessengerJunk({
    required List<String> exclusions,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'scanMessengerJunk',
        {'exclusions': exclusions},
      );
      final items = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      return NativeScanResult(data: items);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<bool> setUninstallWatcherEnabled(bool enabled) async {
    try {
      return (await _channel.invokeMethod<bool>('setUninstallWatcherEnabled', {
            'enabled': enabled,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> armClearCacheForApp(String packageName) async {
    try {
      return (await _channel.invokeMethod<bool>('armClearCacheForApp', {
            'packageName': packageName,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<bool>('openAccessibilitySettings');
    } catch (_) {}
  }

  Future<Map<String, bool>> requestRuntimePermissions() async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'requestRuntimePermissions',
      );
      if (raw == null) return const {};
      return raw.map((k, v) => MapEntry(k.toString(), v == true));
    } catch (_) {
      return const {};
    }
  }

  Future<NativeScanResult<List<MediaCandidate>>> listLargeVideos({
    int minSizeBytes = 5 * 1024 * 1024,
    List<String> exclusions = const [],
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'listLargeVideos',
        {'minSizeBytes': minSizeBytes, 'exclusions': exclusions},
      );
      final items = (raw ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(MediaCandidate.fromMap)
          .toList();
      return NativeScanResult(data: items);
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<Uint8List?> getVideoThumbnail(String path) async {
    try {
      return await _channel.invokeMethod<Uint8List>('getVideoThumbnail', {
        'path': path,
      });
    } catch (_) {
      return null;
    }
  }

  Future<({bool ok, int deletedBytes})> deleteSafUri(
    String uri, {
    List<String> exclusions = const [],
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'deleteSafUri',
        {'uri': uri, 'exclusions': exclusions},
      );
      return (
        ok: raw?['ok'] == true,
        deletedBytes: (raw?['deletedBytes'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return (ok: false, deletedBytes: 0);
    }
  }

  Future<bool> trashMediaByPaths(List<String> paths) async {
    try {
      return (await _channel.invokeMethod<bool>('trashMediaByPaths', {
            'paths': paths,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<TrashResult> trashMediaByPathsDetailed(
    List<String> paths, {
    List<String> exclusions = const [],
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'trashMediaByPathsDetailed',
        {'paths': paths, 'exclusions': exclusions},
      );
      if (raw == null) return TrashResult(skippedPaths: paths);
      return TrashResult.fromMap(raw);
    } on MissingPluginException {
      return TrashResult(skippedPaths: paths);
    } catch (_) {
      return TrashResult(skippedPaths: paths);
    }
  }

  Future<bool> syncSchedulerConfig({
    required List<String> exclusions,
    required List<CustomCleanerRule> customRules,
  }) async {
    try {
      return (await _channel.invokeMethod<bool>('syncSchedulerConfig', {
            'exclusions': exclusions,
            'customRules': customRules.map((r) => r.toMap()).toList(),
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<SchedulerStatus> getSchedulerStatus() async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getSchedulerStatus',
      );
      if (raw == null) return const SchedulerStatus();
      return SchedulerStatus.fromMap(raw);
    } catch (_) {
      return const SchedulerStatus();
    }
  }

  Future<bool> armBatchClearCache(List<String> packages) async {
    try {
      return (await _channel.invokeMethod<bool>('armBatchClearCache', {
            'packages': packages,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Silently clears internal app caches via Shizuku (`pm trim-caches 99999G`) without root.
  Future<Map<String, dynamic>> trimAllCaches() async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'trimAllCaches',
      );
      if (raw == null) {
        return {'ok': false, 'freedBytes': 0, 'message': 'Empty response'};
      }
      return Map<String, dynamic>.from(raw);
    } on MissingPluginException {
      return {
        'ok': false,
        'freedBytes': 0,
        'message': 'Available on Android builds with Shizuku.',
      };
    } catch (e) {
      return {'ok': false, 'freedBytes': 0, 'message': e.toString()};
    }
  }

  Future<void> refreshWidget() async {
    try {
      await _channel.invokeMethod<bool>('refreshWidget');
    } catch (_) {}
  }

  Future<void> openUsageAccessSettings() async {
    try {
      await _channel.invokeMethod<bool>('openUsageAccessSettings');
    } catch (_) {}
  }

  Future<void> openAllFilesSettings() async {
    try {
      await _channel.invokeMethod<bool>('openAllFilesSettings');
    } catch (_) {}
  }

  Future<void> openAppSettings(String packageName) async {
    try {
      await _channel.invokeMethod<bool>('openAppSettings', {
        'packageName': packageName,
      });
    } catch (_) {}
  }

  Future<Map<String, dynamic>> getLatestRelease({
    String repo = 'sahaya-savari/tuya-cleaner',
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getLatestRelease',
        {'repo': repo},
      );
      if (raw == null) {
        return {'ok': false, 'message': 'Empty response'};
      }
      return Map<String, dynamic>.from(raw);
    } on MissingPluginException {
      return {'ok': false, 'message': 'Update check runs on Android builds.'};
    } catch (e) {
      return {'ok': false, 'message': e.toString()};
    }
  }

  Future<void> openUrl(String url) async {
    try {
      await _channel.invokeMethod<bool>('openUrl', {'url': url});
    } catch (_) {}
  }

  Future<Uint8List?> getVideoPreviewThumbnail(String path) async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>(
        'getVideoPreviewThumbnail',
        {'path': path},
      );
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Future<bool> openPreviewFile(String path) async {
    try {
      return await _channel.invokeMethod<bool>('openPreviewFile', {
            'path': path,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
