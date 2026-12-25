import 'package:flutter_test/flutter_test.dart';
import 'package:siftix/models/cleaner_modules.dart';
import 'package:siftix/services/native_storage_bridge.dart';
import 'package:siftix/state/cleaner_controller.dart';

void main() {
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
      minSizeBytes: 1024,
      minAgeDays: 7,
    );
    expect(valid.isValid, true);
    final decoded = CustomCleanerRule.fromJson(valid.toMap());
    expect(decoded.name, 'Old BAK files');
    expect(decoded.extensions, ['bak', 'old']);
    expect(decoded.minAgeDays, 7);
  });

  test('CleanerController supports custom rules, reports, swiper & backup JSON',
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
  });

  test('NativeStorageBridge new methods degrade cleanly without plugin',
      () async {
    final bridge = NativeStorageBridge();
    expect((await bridge.getCapabilities()).supported, false);
    expect((await bridge.scanInstalledApps()).supported, false);
    expect((await bridge.listMediaForSwiper()).supported, false);
    expect((await bridge.scanSimilarPhotos(exclusions: const [])).supported,
        false);
    expect((await bridge.runOneTapSweep(exclusions: const [])).supported,
        false);
    expect(await bridge.trashMedia(const ['content://media/1']), false);
    expect(await bridge.scheduleSweep(enabled: true), false);
    expect((await bridge.scanMessengerJunk(exclusions: const [])).supported,
        false);
    expect(await bridge.setUninstallWatcherEnabled(true), false);
    expect(await bridge.armClearCacheForApp('com.example.app'), false);
    expect((await bridge.squeezeVideo(path: '/x.mp4')).success, false);
  });

  test('CleanerController records space snapshots', () {
    final controller = CleanerController();
    controller.recordSpaceSnapshot(
      freeBytes: 32 * 1024 * 1024 * 1024,
      totalBytes: 128 * 1024 * 1024 * 1024,
    );
    expect(controller.spaceSnapshots.length, 1);
  });
}
