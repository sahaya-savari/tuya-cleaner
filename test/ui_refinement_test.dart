import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siftix/screens/onboarding_screen.dart';
import 'package:siftix/theme/siftix_theme.dart';

void main() {
  test('relativeStoragePath strips Android storage prefixes cleanly', () {
    expect(
      relativeStoragePath('/storage/emulated/0/Pictures/Telegram/a.jpg'),
      'Pictures/Telegram/a.jpg',
    );
    expect(
      relativeStoragePath(
        '/storage/emulated/0/Pictures/Telegram/a.jpg',
        folderOnly: true,
      ),
      'Pictures/Telegram',
    );
    expect(
      relativeStoragePath('/sdcard/DCIM/Camera/clip.mp4', folderOnly: true),
      'DCIM/Camera',
    );
  });

  test('middleEllipsisFilename keeps file extension readable', () {
    final shortened = middleEllipsisFilename(
      '/storage/emulated/0/DCIM/Camera/VID20260208203944_extra_long.mp4',
      maxChars: 24,
    );
    expect(shortened.contains('…'), true);
    expect(shortened.endsWith('.mp4'), true);
    expect(shortened.length, lessThanOrEqualTo(24));

    expect(middleEllipsisFilename('short.jpg', maxChars: 24), 'short.jpg');
  });

  testWidgets('Onboarding permissions page renders cleanly at 360dp and 1.35x text scale',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: SiftixTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.35),
          ),
          child: OnboardingScreen(onFinish: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Advance to Permissions page
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final listView = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    expect(find.text('Media Access'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Notifications'),
      200,
      scrollable: listView,
    );
    expect(find.text('Notifications'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Usage Access'),
      200,
      scrollable: listView,
    );
    expect(find.text('Usage Access'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('All-Files Access'),
      200,
      scrollable: listView,
    );
    expect(find.text('All-Files Access'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Shizuku'),
      200,
      scrollable: listView,
    );
    expect(find.text('Shizuku'), findsOneWidget);

    // Scroll to Shizuku Info and confirm it opens an AlertDialog (not SnackBar)
    await tester.scrollUntilVisible(
      find.text('Info'),
      200,
      scrollable: listView,
    );
    await tester.ensureVisible(find.text('Info'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Info'));
    await tester.pumpAndSettle();
    expect(find.text('About Optional Shizuku'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
