import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siftix/screens/onboarding_screen.dart';
import 'package:siftix/services/native_storage_bridge.dart';
import 'package:siftix/state/cleaner_controller.dart';
import 'package:siftix/theme/siftix_theme.dart';
import 'package:siftix/widgets/cleanup_result_sheet.dart';
import 'package:siftix/widgets/floating_nav_bar.dart';
import 'package:siftix/widgets/file_preview_sheet.dart';
import 'package:siftix/widgets/removal_review_dialog.dart';

void main() {
  test('light and charcoal palettes expose distinct readable surfaces', () {
    expect(SiftixPalette.light.canvas, isNot(SiftixPalette.dark.canvas));
    expect(SiftixPalette.dark.ink.computeLuminance(), greaterThan(0.5));
    expect(SiftixSpacing.xs, 8);
    expect(SiftixSpacing.lg, 24);
  });

  testWidgets('floating tabs expose hold shortcuts', (tester) async {
    var heldIndex = -1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FloatingNavBar(
            activeIndex: 0,
            onSelect: (_) {},
            onAddPressed: () {},
            onLongPress: (index) => heldIndex = index,
          ),
        ),
      ),
    );
    await tester.longPress(find.text('Clean'));
    expect(heldIndex, 1);
  });

  testWidgets('shared file preview shows path, status, and size details', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: SiftixTheme.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showFilePreviewSheet(
                context,
                path: '/storage/emulated/0/DCIM/Camera/sample.jpg',
                sizeBytes: 2 * 1024 * 1024,
                compressedBytes: 1024 * 1024,
                status: 'Keep this copy',
                bridge: NativeStorageBridge(),
              ),
              child: const Text('Preview'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(find.text('sample.jpg'), findsOneWidget);
    expect(find.text('Keep this copy'), findsOneWidget);
    expect(
      find.textContaining('/storage/emulated/0/DCIM/Camera/sample.jpg'),
      findsOneWidget,
    );
    expect(find.text('Compressed copy'), findsOneWidget);
    expect(find.text('Open with Android'), findsOneWidget);
  });

  testWidgets('removal review lists the exact selected items before confirm', (
    tester,
  ) async {
    var confirmed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: SiftixTheme.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                confirmed = await showRemovalReviewDialog(
                  context,
                  title: 'Review before deletion',
                  description: 'Check the selected files.',
                  items: const [
                    RemovalReviewItem(
                      path: '/storage/emulated/0/Pictures/sample.png',
                      name: 'sample.png',
                      sizeBytes: 2048,
                    ),
                    RemovalReviewItem(
                      path: '/storage/emulated/0/Pictures/keeper.png',
                      name: 'keeper.png',
                      sizeBytes: 4096,
                      keep: true,
                    ),
                  ],
                  bridge: NativeStorageBridge(),
                  confirmLabel: 'Delete reviewed files',
                );
              },
              child: const Text('Start removal'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Start removal'));
    await tester.pumpAndSettle();
    expect(find.text('sample.png'), findsOneWidget);
    expect(find.text('keeper.png'), findsOneWidget);
    expect(find.text('KEEP'), findsOneWidget);
    expect(find.textContaining('/storage/emulated/0/Pictures/sample.png'), findsOneWidget);
    expect(find.text('Delete reviewed files'), findsOneWidget);
    expect(confirmed, isFalse);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(confirmed, isFalse);
  });

  testWidgets(
    'cleanup result sheet reports all outcomes and actual freed bytes',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SiftixTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showCleanupResultSheet(
                  context,
                  const CleanupOutcome(
                    deleted: 2,
                    trashed: 1,
                    skipped: 3,
                    failed: 1,
                    bytesFreed: 4096,
                  ),
                ),
                child: const Text('Show result'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show result'));
      await tester.pumpAndSettle();
      expect(find.text('Deleted'), findsOneWidget);
      expect(find.text('Moved to Trash'), findsOneWidget);
      expect(find.text('Skipped'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('4.0 KB'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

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

  testWidgets(
    'Onboarding permissions page renders cleanly at 360dp and 1.35x text scale',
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
    },
  );
}
