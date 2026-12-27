import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siftix/models/cleaner_modules.dart';
import 'package:siftix/models/storage_models.dart';
import 'package:siftix/screens/cleaner_screen.dart';
import 'package:siftix/screens/deduplicator_screen.dart';
import 'package:siftix/screens/media_squeeze_screen.dart';
import 'package:siftix/services/native_storage_bridge.dart';
import 'package:siftix/state/cleaner_controller.dart';
import 'package:siftix/theme/siftix_theme.dart';

void main() {
  testWidgets(
    'Populated Review Queue distinguishes SAFE vs REVIEW and confirms before cleaning',
    (tester) async {
      final controller = CleanerController();
      controller.syncWithLiveDevice(
        volumes: const [
          StorageVolumeInfo(
            name: 'Internal Storage',
            path: '/storage/emulated/0',
            totalBytes: 64 * 1024 * 1024 * 1024,
            usedBytes: 32 * 1024 * 1024 * 1024,
            freeBytes: 32 * 1024 * 1024 * 1024,
            isRemovable: false,
          ),
        ],
        junkItems: const [
          {
            'name': 'stale.tmp',
            'path': '/storage/emulated/0/Download/stale.tmp',
            'sizeBytes': 8 * 1024 * 1024,
            'rule': 'temp_files',
            'safe': true,
          },
          {
            'name': 'old_installer.apk',
            'path': '/storage/emulated/0/Download/old_installer.apk',
            'sizeBytes': 20 * 1024 * 1024,
            'rule': 'obsolete_apk',
            'safe': false,
          },
        ],
        corpseFolders: const [],
        appCaches: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: SiftixTheme.light(),
          home: Scaffold(body: CleanerScreen(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SAFE'), findsOneWidget);
      expect(find.text('REVIEW'), findsOneWidget);
      expect(find.text('stale.tmp'), findsOneWidget);
      expect(find.text('old_installer.apk'), findsOneWidget);

      // Select safe must select ONLY stale.tmp (never REVIEW items!)
      await tester.tap(find.text('Select safe'));
      await tester.pumpAndSettle();
      expect(find.text('8.0 MB selected'), findsOneWidget);
      expect(find.text('Clean now'), findsOneWidget);

      // Tapping Clean now must open explicit confirmation dialog before any deletion
      await tester.tap(find.text('Clean now'));
      await tester.pumpAndSettle();
      expect(find.text('Clean 1 selected item?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(controller.currentDevice.items.every((i) => !i.cleaned), true);
    },
  );

  testWidgets('MediaSqueeze defaults to keeping originals safe (Replace OFF)', (
    tester,
  ) async {
    final controller = CleanerController();
    await tester.pumpWidget(
      MaterialApp(
        theme: SiftixTheme.light(),
        home: MediaSqueezeScreen(
          controller: controller,
          bridge: NativeStorageBridge(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Move original to Trash'), findsOneWidget);
    expect(
      find.text('OFF (recommended): keeps original safe and saves a new copy.'),
      findsOneWidget,
    );
    final switchWidget = tester.widget<SwitchListTile>(
      find.byType(SwitchListTile),
    );
    expect(switchWidget.value, false);
  });

  test('removeScheduleTask deletes scheduled item and addDeviceProfile adds zero fake junk', () {
    final controller = CleanerController();
    controller.addScheduleTask(
      title: 'Test Sweep',
      description: 'Verify delete support',
      startHour: 16,
      categories: const [CleanupCategoryId.cache],
    );
    expect(
      controller.schedulesForSelectedDay.any((t) => t.title == 'Test Sweep'),
      true,
    );
    final taskId = controller.schedulesForSelectedDay
        .firstWhere((t) => t.title == 'Test Sweep')
        .id;
    controller.removeScheduleTask(taskId);
    expect(
      controller.schedulesForSelectedDay.any((t) => t.id == taskId),
      false,
    );

    controller.addDeviceProfile(
      name: 'Tablet',
      type: DeviceType.tablet,
      totalStorageGb: 128,
    );
    expect(controller.currentDevice.name, 'Tablet');
    expect(controller.currentDevice.items, isEmpty);
    expect(controller.currentDevice.usedStorageGb, 0.0);
    expect(controller.currentDevice.trendPercent, 0.0);
  });

  test('middleEllipsisFilename keeps .jpg extension at maxChars 17 and dupBytes matches One-Tap', () {
    final shortName = middleEllipsisFilename(
      'IMG20261019194128.jpg',
      maxChars: 17,
    );
    expect(shortName.endsWith('.jpg'), true);
    expect(shortName.length, lessThanOrEqualTo(17));

    const groups = [
      DuplicateGroup(
        hash: 'abc12345',
        sizeBytes: 14 * 1024 * 1024,
        paths: ['/a/1.jpg', '/b/1.jpg'],
        isSimilar: false,
      ),
    ];
    final dupBytes = groups.fold<int>(
      0,
      (sum, g) => sum + g.sizeBytes * g.safeAutoSelectPaths().length,
    );
    expect(dupBytes, 14 * 1024 * 1024);
  });

  testWidgets(
    'Deduplicator shows Similarity threshold slider in Similar (dHash) mode',
    (tester) async {
      final controller = CleanerController();
      await tester.pumpWidget(
        MaterialApp(
          theme: SiftixTheme.light(),
          home: DeduplicatorScreen(
            controller: controller,
            bridge: NativeStorageBridge(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.text('Similar photos'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.textContaining('Similarity (Balanced'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
    },
  );
}
