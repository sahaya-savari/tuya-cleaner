import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:siftix/main.dart';
import 'package:siftix/state/cleaner_controller.dart';
import 'package:siftix/theme/siftix_theme.dart';

void main() {
  testWidgets('Tuya renders home screen and switches tabs', (tester) async {
    await tester.pumpWidget(const SiftixApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome, $kAppName'), findsOneWidget);
    expect(find.text('Scan now'), findsOneWidget);
    expect(find.text('Cleaners'), findsOneWidget);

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
      pathPrefix: 'chrome',
      note: 'Keep browser cache',
    );
    expect(controller.isPathProtected('/Android/data/com.android.chrome/cache'), true);
    expect(controller.filteredItems.length, lessThan(initialCount));
  });
}
