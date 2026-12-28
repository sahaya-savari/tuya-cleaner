import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siftix/models/cleaner_modules.dart';
import 'package:siftix/services/native_storage_bridge.dart';
import 'package:siftix/state/cleaner_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'theme selection persists without changing other safety preferences',
    () async {
      SharedPreferences.setMockInitialValues({'tuya_safe_mode_v1': true});
      final controller = CleanerController();
      await controller.setThemeModePreference('dark');
      final prefs = await SharedPreferences.getInstance();
      expect(controller.themeModePreference, 'dark');
      expect(prefs.getString('tuya_theme_mode_v1'), 'dark');
      expect(prefs.getBool('tuya_safe_mode_v1'), isTrue);
      controller.dispose();
    },
  );

  test('DuplicateGroup enforces keep-at-least-1 safety invariant', () {
    const exact = DuplicateGroup(
      hash: 'deadbeef',
      sizeBytes: 2048,
      paths: ['/a.jpg', '/b.jpg', '/c.jpg'],
    );
    expect(exact.safeAutoSelectPaths(), ['/b.jpg', '/c.jpg']);
    expect(exact.safeAutoSelectPaths(keepNewest: true), ['/a.jpg', '/b.jpg']);
    expect(exact.safeAutoSelectPaths().length, lessThan(exact.paths.length));

    const similar = DuplicateGroup(
      hash: 'aabbcc',
      sizeBytes: 2048,
      paths: ['/a.jpg', '/b.jpg'],
      isSimilar: true,
    );
    // Visually similar photos must always require manual review.
    expect(similar.safeAutoSelectPaths(), isEmpty);
  });

  test('CustomCleanerRule validation and roundtrip JSON', () {
    const invalid = CustomCleanerRule(id: '1', name: 'Empty');
    expect(invalid.isValid, false);

    const valid = CustomCleanerRule(
      id: '2',
      name: 'Old BAK files',
      extensions: ['bak', 'old'],
      namePattern: '*.old',
      namePatternMode: 'glob',
      targetType: 'files',
      minSizeBytes: 1024,
      minAgeDays: 7,
    );
    expect(valid.isValid, true);
    final decoded = CustomCleanerRule.fromJson(valid.toMap());
    expect(decoded.name, 'Old BAK files');
    expect(decoded.extensions, ['bak', 'old']);
    expect(decoded.minAgeDays, 7);
    expect(decoded.namePattern, '*.old');
    expect(decoded.namePatternMode, 'glob');
  });

  test(
    'InstalledAppInfo keeps disabled state and defaults old records to enabled',
    () {
      final frozen = InstalledAppInfo.fromMap({
        'packageName': 'com.example.reader',
        'appLabel': 'Reader',
        'isSystem': false,
        'isArchived': false,
        'isEnabled': false,
      });
      final legacy = InstalledAppInfo.fromMap({
        'packageName': 'com.example.music',
        'appLabel': 'Music',
      });

      expect(frozen.isEnabled, isFalse);
      expect(legacy.isEnabled, isTrue);
    },
  );

  test('Swiper sessions restore their candidate order and undo history', () {
    const session = SwiperSessionRecord(
      id: 'sw_saved',
      label: 'ALL · OLDEST_FIRST',
      totalItems: 2,
      currentIndex: 1,
      keptCount: 0,
      trashedCount: 1,
      createdAtMs: 1,
      trashedUris: ['content://media/1'],
      sortOrder: 'OLDEST_FIRST',
      fileTypeFilter: 'ALL',
      history: [true],
      items: [
        {
          'uri': 'content://media/1',
          'name': 'sample.jpg',
          'path': '/storage/emulated/0/DCIM/sample.jpg',
          'sizeBytes': 100,
          'modifiedMs': 2,
          'mimeType': 'image/jpeg',
        },
      ],
    );
    final restored = SwiperSessionRecord.fromJson(session.toJson());
    expect(restored.currentIndex, 1);
    expect(restored.history, [true]);
    expect(restored.items.single['uri'], 'content://media/1');
    expect(restored.fileTypeFilter, 'ALL');
  });

  test(
    'AppCacheEntry keeps all accessible cache paths and legacy path data',
    () {
      final multiPath = AppCacheEntry.fromMap({
        'packageName': 'com.example.app',
        'appLabel': 'Example',
        'cacheBytes': 4096,
        'dataBytes': 8192,
        'cleanablePaths': [
          '/Android/data/com.example.app/cache',
          '/Android/data/com.example.app/files/cache',
        ],
        'cleanableBytes': 2048,
        'source': 'storage_stats+shizuku',
      });
      expect(multiPath.canCleanDirectly, isTrue);
      expect(multiPath.directCachePaths, [
        '/Android/data/com.example.app/cache',
        '/Android/data/com.example.app/files/cache',
      ]);

      final legacy = AppCacheEntry.fromMap({
        'packageName': 'com.example.legacy',
        'appLabel': 'Legacy',
        'cacheBytes': 1024,
        'dataBytes': 0,
        'cleanablePath': '/Android/data/com.example.legacy/cache',
      });
      expect(legacy.directCachePaths, [
        '/Android/data/com.example.legacy/cache',
      ]);
    },
  );

  test(
    'CleanerController supports custom rules, reports, swiper & backup JSON',
    () {
      final controller = CleanerController();

      controller.addCustomRule(
        const CustomCleanerRule(
          id: 'cr_test',
          name: 'Crash dumps',
          extensions: ['dmp'],
        ),
      );
      expect(controller.customRules.length, 1);

      controller.recordReport(
        tool: 'Deep Cleaner',
        itemsAffected: 4,
        bytesFreed: 12 * 1024 * 1024,
        summary: 'Removed temp logs',
      );
      expect(controller.reports.length, 1);

      controller.saveSwiperSession(
        const SwiperSessionRecord(
          id: 'sw_1',
          label: 'IMAGES · OLDEST_FIRST',
          totalItems: 10,
          currentIndex: 3,
          keptCount: 2,
          trashedCount: 1,
          createdAtMs: 123456,
          trashedUris: ['content://media/1'],
        ),
      );
      expect(controller.swiperSessions.length, 1);

      final backup = controller.exportSettingsJson();
      final restored = CleanerController();
      expect(restored.importSettingsJson(backup), true);
      expect(restored.customRules.length, 1);
      expect(restored.customRules.first.name, 'Crash dumps');
      expect(restored.swiperSessions.length, 1);
      expect(restored.importSettingsJson('{not json'), false);
    },
  );

  test(
    'NativeStorageBridge new methods degrade cleanly without plugin',
    () async {
      final bridge = NativeStorageBridge();
      expect((await bridge.getCapabilities()).supported, false);
      expect((await bridge.scanInstalledApps()).supported, false);
      expect((await bridge.listMediaForSwiper()).supported, false);
      expect(
        (await bridge.scanSimilarPhotos(exclusions: const [])).supported,
        false,
      );
      expect(
        (await bridge.runOneTapSweep(exclusionsByModule: const {})).supported,
        false,
      );
      expect(await bridge.trashMedia(const ['content://media/1']), false);
      expect(await bridge.scheduleSweep(enabled: true), false);
      expect(
        (await bridge.scanMessengerJunk(exclusions: const [])).supported,
        false,
      );
      expect(await bridge.setUninstallWatcherEnabled(true), false);
      expect(await bridge.armClearCacheForApp('com.example.app'), false);
      expect((await bridge.squeezeVideo(path: '/x.mp4')).success, false);
    },
  );

  test('CleanerController records space snapshots', () {
    final controller = CleanerController();
    controller.recordSpaceSnapshot(
      freeBytes: 32 * 1024 * 1024 * 1024,
      totalBytes: 128 * 1024 * 1024 * 1024,
    );
    expect(controller.spaceSnapshots.length, 1);
  });

  test('DuplicateGroup policies always keep at least one copy', () {
    const group = DuplicateGroup(
      hash: '112233',
      sizeBytes: 4096,
      paths: [
        '/storage/emulated/0/Download/very_long_duplicate_name.jpg',
        '/storage/emulated/0/DCIM/a.jpg',
        '/storage/emulated/0/Backup/older_folder/b.jpg',
      ],
    );
    expect(group.pickKeepIndex(policy: 'keep_oldest'), 0);
    expect(group.pickKeepIndex(policy: 'keep_newest'), 2);
    expect(group.pickKeepIndex(policy: 'keep_shortest'), 1);
    expect(
      group.pickKeepIndex(policy: 'preferred_folder', preferredFolder: 'DCIM'),
      1,
    );
    for (final p in [
      'keep_oldest',
      'keep_newest',
      'keep_shortest',
      'preferred_folder',
    ]) {
      expect(
        group.safeAutoSelectPaths(policy: p, preferredFolder: 'DCIM').length,
        group.paths.length - 1,
      );
    }
  });

  test(
    'Duplicate keeper policies use file dates and prefer primary storage',
    () {
      const group = DuplicateGroup(
        hash: 'abc',
        sizeBytes: 100,
        paths: [
          '/storage/1234-5678/DCIM/copy.jpg',
          '/storage/emulated/0/DCIM/original.jpg',
        ],
        fileMeta: {
          '/storage/1234-5678/DCIM/copy.jpg': {
            'sizeBytes': 100,
            'lastModifiedMs': 200,
          },
          '/storage/emulated/0/DCIM/original.jpg': {
            'sizeBytes': 100,
            'lastModifiedMs': 100,
          },
        },
      );
      expect(group.pickKeepIndex(policy: 'keep_oldest'), 1);
      expect(group.pickKeepIndex(policy: 'keep_newest'), 0);
      expect(group.pickKeepIndex(policy: 'keep_primary_storage'), 1);
      expect(group.safeAutoSelectPaths(policy: 'keep_primary_storage'), [
        '/storage/1234-5678/DCIM/copy.jpg',
      ]);
    },
  );

  test(
    'CleanerController syncWithLiveDevice updates active device & items',
    () {
      final controller = CleanerController();
      controller.syncWithLiveDevice(
        volumes: const [
          StorageVolumeInfo(
            name: 'Internal Storage',
            path: '/storage/emulated/0',
            totalBytes: 128 * 1024 * 1024 * 1024,
            usedBytes: 64 * 1024 * 1024 * 1024,
            freeBytes: 64 * 1024 * 1024 * 1024,
            isRemovable: false,
          ),
        ],
        junkItems: const [
          {
            'name': 'cache.tmp',
            'path': '/storage/emulated/0/cache.tmp',
            'sizeBytes': 5 * 1024 * 1024,
            'rule': 'temp_files',
            'safe': true,
          },
        ],
        corpseFolders: const [],
        appCaches: const [],
      );
      expect(controller.currentDevice.id, 'dev_live_android');
      expect(controller.currentDevice.items.length, 1);
      expect(controller.spaceSnapshots.isNotEmpty, true);
    },
  );

  test('isMediaFilePath and SchedulerStatus parsing', () {
    expect(isMediaFilePath('/DCIM/photo.JPG'), true);
    expect(isMediaFilePath('/Movies/clip.mp4'), true);
    expect(isMediaFilePath('/Download/app.apk'), false);
    final st = SchedulerStatus.fromMap({
      'enabled': true,
      'jobPending': true,
      'intervalHours': 12,
      'requireCharging': false,
      'lastRunMs': 1000,
      'lastCount': 5,
      'lastBytes': 2048,
    });
    expect(st.enabled, true);
    expect(st.intervalHours, 12);
    expect(st.lastCount, 5);
  });

  test('StorageVolumeInfo exposes removable-volume direct access state', () {
    final volume = StorageVolumeInfo.fromMap({
      'name': 'ABCD-1234',
      'path': '/storage/ABCD-1234',
      'totalBytes': 1000,
      'usedBytes': 600,
      'freeBytes': 400,
      'isRemovable': true,
      'directAccessAvailable': false,
    });
    expect(volume.isRemovable, isTrue);
    expect(volume.directAccessAvailable, isFalse);
    expect(volume.usedRatio, closeTo(0.6, 0.001));
  });

  test(
    'New NativeStorageBridge methods degrade cleanly without plugin',
    () async {
      final bridge = NativeStorageBridge();
      expect(await bridge.requestRuntimePermissions(), isEmpty);
      expect((await bridge.listLargeVideos()).supported, false);
      expect(await bridge.getVideoThumbnail('/x.mp4'), isNull);
      expect(await bridge.deleteSafUri('content://doc/1'), (
        ok: false,
        deletedBytes: 0,
      ));
      expect(await bridge.trashMediaByPaths(const ['/a.jpg']), false);
      expect(
        await bridge.syncSchedulerConfig(
          exclusions: const [],
          customRules: const [],
        ),
        false,
      );
      expect((await bridge.getSchedulerStatus()).enabled, false);
      expect(await bridge.armBatchClearCache(const ['com.example.app']), false);
      expect(await bridge.getVideoPreviewThumbnail('/x.mp4'), isNull);
      expect(await bridge.openPreviewFile('/x.mp4'), false);
      expect((await bridge.trimAllCaches())['ok'], false);
      expect(await bridge.cancelDuplicateScan(), false);
    },
  );

  test('SAF delete result preserves provider-reported bytes', () async {
    const channel = MethodChannel('tuya.test/saf-delete');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'deleteSafUri');
          return {'ok': true, 'deletedBytes': 4096};
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    final result = await NativeStorageBridge(channel: channel).deleteSafUri(
      'content://provider/document/primary%3ADownload%2Ffixture.txt',
    );
    expect(result.ok, isTrue);
    expect(result.deletedBytes, 4096);
  });

  test(
    'scan progress, file metadata and changed-delete results parse cleanly',
    () {
      final progress = DuplicateProgress.fromMap({
        'stage': 'full_hash',
        'processed': 12,
        'total': 40,
        'elapsedMs': 2400,
        'cancelled': false,
      });
      expect(progress.stageLabel, 'Comparing file contents…');
      expect(progress.fraction, closeTo(0.3, 0.001));

      final appCacheProgress = AppCacheScanProgress.fromMap({
        'stage': 'checking',
        'checkedPackages': 134,
        'totalPackages': 268,
        'elapsedMs': 6400,
      });
      expect(appCacheProgress.checkedPackages, 134);
      expect(appCacheProgress.totalPackages, 268);
      expect(appCacheProgress.fraction, closeTo(0.5, 0.001));
      expect(const AppCacheScanProgress(stage: 'shizuku').fraction, isNull);

      final group = DuplicateGroup.fromMap({
        'hash': 'deadbeef',
        'sizeBytes': 4096,
        'paths': ['/a.jpg', '/b.jpg'],
        'fileMeta': {
          '/a.jpg': {'sizeBytes': 4096, 'lastModifiedMs': 1700000000000},
        },
      });
      expect(group.fileMeta['/a.jpg']?['sizeBytes'], 4096);
      expect(group.fileMeta['/a.jpg']?['lastModifiedMs'], 1700000000000);

      final del = DeleteResult.fromMap({
        'deletedCount': 1,
        'freedBytes': 4096,
        'skippedChanged': ['/b.jpg'],
      });
      expect(del.skippedChanged, ['/b.jpg']);
    },
  );
}
