import 'package:flutter_test/flutter_test.dart';

import 'package:siftix/main.dart';
import 'package:siftix/state/cleaner_controller.dart';
import 'package:siftix/theme/siftix_theme.dart';

void main() {
  testWidgets('Siftix renders home screen and switches tabs', (tester) async {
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
    expect(find.text('SD Card 128 GB'), findsOneWidget);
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
}
