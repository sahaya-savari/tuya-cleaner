import 'package:flutter/services.dart';

import '../models/cleaner_modules.dart';

class NativeScanResult<T> {
  const NativeScanResult({
    required this.data,
    this.supported = true,
    this.needsPermission = false,
    this.scopedStorageRestricted = false,
    this.message,
  });

  final T data;
  final bool supported;
  final bool needsPermission;
  final bool scopedStorageRestricted;
  final String? message;
}

class NativeStorageBridge {
  NativeStorageBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.tuya.cleaner/storage');

  final MethodChannel _channel;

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
        message: 'Native Android bridge unavailable in this preview environment.',
      );
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<MediaBreakdownItem>>> getStorageBreakdown() async {
    try {
      final raw =
          await _channel.invokeMethod<List<dynamic>>('getStorageBreakdown');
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

  Future<NativeScanResult<List<AppCacheEntry>>> scanAppCaches() async {
    try {
      final raw =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('scanAppCaches');
      final needsPerm = (raw?['needsPermission'] as bool?) ?? false;
      final entries = ((raw?['entries'] as List<dynamic>?) ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(AppCacheEntry.fromMap)
          .toList();
      return NativeScanResult(
        data: entries,
        needsPermission: needsPerm,
        message: needsPerm
            ? 'Grant Usage Access to read per-app cache sizes.'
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
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'scanDuplicates',
        {'exclusions': exclusions, 'minSizeBytes': minSizeBytes},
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
      final folders = ((raw?['folders'] as List<dynamic>?) ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      return NativeScanResult(
        data: folders,
        scopedStorageRestricted: restricted,
        message: restricted
            ? 'Android Scoped Storage restricts direct Android/data inspection.'
            : null,
      );
    } on MissingPluginException {
      return const NativeScanResult(data: [], supported: false);
    } catch (e) {
      return NativeScanResult(data: const [], message: e.toString());
    }
  }

  Future<NativeScanResult<List<Map<String, dynamic>>>> scanSystemJunk({
    required List<String> exclusions,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'scanSystemJunk',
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

  Future<SqueezeResult> squeezeImage({
    required String path,
    int quality = 78,
    int maxDimension = 1920,
    bool useWebP = true,
  }) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'squeezeImage',
        {
          'path': path,
          'quality': quality,
          'maxDimension': maxDimension,
          'useWebP': useWebP,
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

  Future<void> openUsageAccessSettings() async {
    try {
      await _channel.invokeMethod<bool>('openUsageAccessSettings');
    } catch (_) {}
  }

  Future<void> openAppSettings(String packageName) async {
    try {
      await _channel.invokeMethod<bool>(
        'openAppSettings',
        {'packageName': packageName},
      );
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
      return {
        'ok': false,
        'message': 'Update check runs on Android builds.',
      };
    } catch (e) {
      return {'ok': false, 'message': e.toString()};
    }
  }

  Future<void> openUrl(String url) async {
    try {
      await _channel.invokeMethod<bool>('openUrl', {'url': url});
    } catch (_) {}
  }
}
