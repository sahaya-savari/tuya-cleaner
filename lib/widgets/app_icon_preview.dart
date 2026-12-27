import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';

class AppIconPreview extends StatefulWidget {
  const AppIconPreview({
    super.key,
    required this.bridge,
    required this.packageName,
    this.size = 44,
  });

  final NativeStorageBridge bridge;
  final String packageName;
  final double size;

  @override
  State<AppIconPreview> createState() => _AppIconPreviewState();
}

class _AppIconPreviewState extends State<AppIconPreview> {
  Future<Uint8List?>? _iconRequest;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AppIconPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.packageName != widget.packageName ||
        oldWidget.bridge != widget.bridge) {
      _load();
    }
  }

  void _load() {
    _iconRequest = widget.bridge.getInstalledAppIcon(widget.packageName);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _iconRequest,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: SiftixPalette.of(context).surfaceSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        clipBehavior: Clip.antiAlias,
        child: bytes == null
            ? Icon(
                Icons.android_rounded,
                size: widget.size * 0.54,
                color: SiftixPalette.of(context).inkSecondary,
              )
            : Image.memory(bytes, fit: BoxFit.contain),
      );
    },
  );
}
