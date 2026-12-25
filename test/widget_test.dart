import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:siftix/main.dart';
import 'package:siftix/models/cleaner_modules.dart';
import 'package:siftix/services/native_storage_bridge.dart';
import 'package:siftix/state/cleaner_controller.dart';
import 'package:siftix/theme/siftix_theme.dart';

void main() {
  testWidgets('Tuya renders home screen and switches across tabs & modules',
      (tester) async {
    await tester.pumpWidget(const SiftixApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome, $kAppName'), findsOneWidget);
    expect(find.text('Scan now'), findsOneWidget);
    expect(find.text('Cleaners'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Clean'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modules (6)'));
    await tester.pumpAndSettle();
    expect(find.text('AppCleaner'), findsOneWidget);
    expect(find.text('Deduplicator'), findsOneWidget);
    expect(find.text('CorpseFinder'), findsOneWidget);
    expect(find.text('SystemCleaner'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Schedule'));
    await tester.pumpAndSettle();
    expect(find.text('Schedule'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Devices'));
    await tester.pumpAndSettle();
    expect(find.text('Devices'), findsOneWidget);
    expect(find.text('Pixel 9 Pro'), findsOneWidget);
    final devicesList = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Protected Paths'),
      300,
      scrollable: devicesList,
    );
    expect(find.text('Protected Paths'), findsOneWidget);
  });

  test('CleanerController switches device and adds schedule', () {
    final controller = CleanerController();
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

  test('ExclusionRule protects matched paths from cleaning queue', () {
    final controller = CleanerController();
    controller.selectDevice('dev_pixel');
    final initialCount = controller.filteredItems.length;

    controller.addExclusionRule(
      pathPrefix: '/Android/data/com.android.chrome/cache',
      note: 'Keep browser cache',
    );
    expect(controller.isPathProtected('/Android/data/com.android.chrome/cache'), true);
    expect(controller.filteredItems.length, lessThan(initialCount));
  });

  test('DuplicateGroup and SqueezeResult math are safe', () {
    const group = DuplicateGroup(
      hash: 'abc123',
      sizeBytes: 1024 * 1024,
      paths: ['/a.jpg', '/b.jpg', '/c.jpg'],
    );
    expect(group.reclaimableBytes, 2 * 1024 * 1024);

    const single = DuplicateGroup(hash: 'only', sizeBytes: 5000, paths: ['/a.jpg']);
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
