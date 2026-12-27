import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:siftix/data/storage_repository.dart';
import 'package:siftix/main.dart';
import 'package:siftix/models/cleaner_modules.dart';
import 'package:siftix/models/storage_models.dart';
import 'package:siftix/services/native_storage_bridge.dart';
import 'package:siftix/state/cleaner_controller.dart';
import 'package:siftix/theme/siftix_theme.dart';

void main() {
  testWidgets('main tabs remain renderable at narrow width and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await tester.pumpWidget(const SiftixApp());
    await tester.pumpAndSettle();
    if (find.text('Skip for now').evaluate().isNotEmpty) {
      await tester.tap(find.text('Skip for now'));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull, reason: 'large-text Home layout');

    for (final tab in const ['Clean', 'Schedule', 'Settings', 'Home']) {
      await tester.tap(find.bySemanticsLabel(tab));
      await tester.pumpAndSettle();
      final layoutException = tester.takeException();
      expect(layoutException, isNull, reason: '$tab layout at 2x text');
    }
  });

  testWidgets(
    'Tuya renders onboarding, home screen, and switches across tabs',
    (tester) async {
      await tester.pumpWidget(const SiftixApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'initial launch layout');

      // First launch shows Welcome onboarding with Terms & Privacy links.
      if (find.text('Welcome to $kAppName').evaluate().isNotEmpty) {
        expect(find.text('Terms'), findsOneWidget);
        expect(find.text('Privacy Policy'), findsOneWidget);
        await tester.tap(find.text('Skip for now'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'welcome dismiss');
      }

      expect(find.text(kAppName), findsOneWidget);
      expect(find.text('Scan Phone'), findsOneWidget);
      expect(find.text('Tools'), findsOneWidget);
      expect(find.text('Free space'), findsOneWidget);
      expect(find.text('Last scan'), findsOneWidget);
      expect(find.text('To review'), findsOneWidget);
      expect(find.text('Reclaimable'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Home layout');

      await tester.drag(find.byType(PageView), const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.text('Review queue is empty'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.text('Scan Phone'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Clean'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Clean tab layout');
      expect(find.text('Review queue is empty'), findsOneWidget);
      await tester.tap(find.text('Modules (6)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Modules layout');
      expect(
        find.text('Access & diagnostics'),
        findsNothing,
      ); // hidden when no native bridge
      expect(find.text('Quick tools'), findsOneWidget);
      expect(find.text('Cleaning modules'), findsOneWidget);
      expect(find.text('Large Files'), findsOneWidget);
      expect(find.text('AppCleaner'), findsOneWidget);
      expect(find.text('Deduplicator'), findsOneWidget);
      expect(find.text('CorpseFinder'), findsOneWidget);
      expect(find.text('SystemCleaner'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Schedule'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Schedule layout');
      expect(find.text('Schedule'), findsWidgets);

      await tester.tap(find.bySemanticsLabel('Settings'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Settings layout');
      expect(find.text('Device & Settings'), findsOneWidget);
      expect(find.textContaining('GB of'), findsOneWidget);
      expect(find.text('Not scanned yet'), findsOneWidget);
      final devicesList = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Protected Paths'),
        300,
        scrollable: devicesList,
      );
      expect(find.text('Protected Paths'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Privacy Policy'),
        300,
        scrollable: devicesList,
      );
      expect(find.text('Open Source & Collaborate'), findsOneWidget);
      expect(find.text('Terms & Conditions'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
    },
  );

  test('CleanerController switches simulated device and adds schedule', () {
    final controller = CleanerController(
      repository: SimulatedStorageRepository(),
    );
    expect(controller.devices.length, greaterThanOrEqualTo(4));

    controller.selectDevice('dev_sd');
    expect(controller.currentDevice.name, 'SD Card 128 GB');

    final beforeCount = controller.schedulesForSelectedDay.length;
    controller.addScheduleTask(
      title: 'Nightly SD sweep',
      description: 'Clears stale thumbnails',
      startHour: 20,
      categories: const [],
    );
    expect(controller.schedulesForSelectedDay.length, beforeCount + 1);
  });

  test('ExclusionRule protects matched paths using boundary-safe matching', () {
    const docsRule = ExclusionRule(
      id: 'ex_docs',
      pathPrefix: '/Documents',
      note: 'Protect docs',
    );
    expect(docsRule.matches('/storage/emulated/0/Documents/report.pdf'), true);
    expect(
      docsRule.matches('/storage/emulated/0/DocumentsBackup/tmp.log'),
      false,
    );
    expect(
      docsRule.matches('/storage/emulated/0/foo/../Documents/a.pdf'),
      true,
    );

    final controller = CleanerController(
      repository: SimulatedStorageRepository(),
    );
    controller.selectDevice('dev_pixel');
    final initialCount = controller.filteredItems.length;

    controller.addExclusionRule(
      pathPrefix: 'com.android.chrome',
      note: 'Keep browser cache',
    );
    expect(
      controller.isPathProtected('/Android/data/com.android.chrome/cache'),
      true,
    );
    expect(controller.filteredItems.length, lessThan(initialCount));
  });

  test('scoped exclusions stay backward compatible and module-specific', () {
    const scoped = ExclusionRule(
      id: 'ex_camera',
      pathPrefix: '/DCIM/Camera',
      note: 'Keep originals',
      moduleScopes: {'mediaSqueeze'},
    );
    final restored = ExclusionRule.fromJson(scoped.toJson());
    expect(restored.moduleScopes, {'mediaSqueeze'});
    expect(restored.appliesTo('mediaSqueeze'), true);
    expect(restored.appliesTo('deduplicator'), false);

    const legacy = ExclusionRule(
      id: 'legacy',
      pathPrefix: '/Documents',
      note: 'Old backup',
    );
    expect(ExclusionRule.fromJson(legacy.toJson()).moduleScopes, isNull);
    expect(legacy.appliesTo('swiper'), true);
  });

  test('DuplicateGroup and SqueezeResult math are safe', () {
    const group = DuplicateGroup(
      hash: 'abc123',
      sizeBytes: 1024 * 1024,
      paths: ['/a.jpg', '/b.jpg', '/c.jpg'],
    );
    expect(group.reclaimableBytes, 2 * 1024 * 1024);

    const single = DuplicateGroup(
      hash: 'only',
      sizeBytes: 5000,
      paths: ['/a.jpg'],
    );
    expect(single.reclaimableBytes, 0);

    const squeeze = SqueezeResult(
      success: true,
      originalBytes: 4000,
      compressedBytes: 1500,
      outputPath: '/out.webp',
    );
    expect(squeeze.savedBytes, 2500);
  });

  test('NativeStorageBridge degrades gracefully without plugin', () async {
    final bridge = NativeStorageBridge();
    final vols = await bridge.getVolumes();
    expect(vols.supported, false);
    expect(vols.data, isEmpty);
  });
}
