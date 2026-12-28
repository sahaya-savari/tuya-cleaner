import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siftix/widgets/full_result_list_sheet.dart';

void main() {
  testWidgets('full result sheet exposes every item and refreshes selection', (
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

    final selected = <int>{};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => FullResultListSheet(
                    title: 'System Cleaner matches',
                    itemCount: 80,
                    itemBuilder: (context, index, refresh) => ListTile(
                      title: Text('Candidate $index'),
                      selected: selected.contains(index),
                      onTap: () {
                        selected.add(index);
                        refresh();
                      },
                    ),
                  ),
                ),
                child: const Text('Open results'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open results'));
    await tester.pumpAndSettle();
    expect(find.text('System Cleaner matches · 80'), findsOneWidget);

    final firstCandidate = find.text('Candidate 0');
    await tester.tap(firstCandidate);
    await tester.pump();
    final firstTile = find.ancestor(
      of: firstCandidate,
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(firstTile).selected, isTrue);

    await tester.scrollUntilVisible(
      find.text('Candidate 79'),
      240,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Candidate 79'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
