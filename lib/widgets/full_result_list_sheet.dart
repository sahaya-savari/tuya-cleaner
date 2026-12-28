import 'package:material_ui/material_ui.dart';

/// Lazy, scrollable review surface for findings hidden by a compact overview.
class FullResultListSheet extends StatefulWidget {
  const FullResultListSheet({
    super.key,
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
  });

  final String title;
  final int itemCount;
  final Widget Function(BuildContext context, int index, VoidCallback refresh)
  itemBuilder;

  @override
  State<FullResultListSheet> createState() => _FullResultListSheetState();
}

class _FullResultListSheetState extends State<FullResultListSheet> {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.title} · ${widget.itemCount}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close results',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                itemCount: widget.itemCount,
                itemBuilder: (context, index) =>
                    widget.itemBuilder(context, index, () => setState(() {})),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
