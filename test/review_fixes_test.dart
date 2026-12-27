import 'package:flutter_test/flutter_test.dart';
import 'package:siftix/models/cleaner_modules.dart';
import 'package:siftix/models/storage_models.dart';
import 'package:siftix/services/native_storage_bridge.dart';
import 'package:siftix/state/cleaner_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('isNewerVersion compares semantic versions properly', () {
    expect(isNewerVersion('v1.0.4', '1.0.0'), true);
    expect(isNewerVersion('v1.1.0', '1.0.9'), true);
    expect(isNewerVersion('v2.0.0', '1.9.9+12'), true);
    expect(isNewerVersion('v1.0.0', '1.0.0'), false);
    expect(isNewerVersion('v1.0.0', '1.0.0+1'), false);
    expect(isNewerVersion('v0.9.9', '1.0.0'), false);
    expect(isNewerVersion('v1.0.3', '1.0.4'), false);
    expect(isNewerVersion('1.2', '1.1.9'), true);
    expect(isNewerVersion('v1.0.0-beta', '1.0.0'), false);
  });

  test('CleanupItem preserves exact byte sizes and roundtrips JSON', () {
    const bytes = 207 * 1024;
    const item = CleanupItem(
      id: 'item_1',
      category: CleanupCategoryId.residuals,
      name: 'small_cache.tmp',
      path: '/storage/emulated/0/Download/small_cache.tmp',
      sizeMb: 0,
      sizeBytes: bytes,
      safeToClean: true,
      lastModified: 'temp',
    );
    expect(formatExactBytes(item.sizeBytes), '207 KB');

    final restored = CleanupItem.fromJson(item.toFullJson());
    expect(restored.sizeBytes, bytes);
    expect(restored.name, 'small_cache.tmp');
    expect(restored.safeToClean, true);
  });

  test('Mandatory protected paths cannot be toggled off or removed', () {
    final controller = CleanerController();
    final initialIds = controller.exclusions.map((e) => e.id).toSet();
    expect(initialIds, contains('ex_whatsapp'));
    expect(initialIds, contains('ex_docs'));

    controller.toggleExclusionRule('ex_whatsapp');
    controller.removeExclusionRule('ex_whatsapp');
    expect(
      controller.exclusions.any((e) => e.id == 'ex_whatsapp' && e.enabled),
      true,
    );

    controller.toggleExclusionRule('ex_docs');
    controller.removeExclusionRule('ex_docs');
    expect(
      controller.exclusions.any((e) => e.id == 'ex_docs' && e.enabled),
      true,
    );

    controller.addExclusionRule(pathPrefix: '/CustomSafe', note: 'Mine');
    final custom = controller.exclusions.firstWhere(
      (e) => e.pathPrefix == '/CustomSafe',
    );
    expect(CleanerController.isMandatoryExclusion(custom), false);
    controller.toggleExclusionRule(custom.id);
    expect(
      controller.exclusions.firstWhere((e) => e.id == custom.id).enabled,
      false,
    );
    controller.removeExclusionRule(custom.id);
    expect(controller.exclusions.any((e) => e.id == custom.id), false);
  });

  test('isLikelyMediaPath reuses isMediaFilePath accurately', () {
    expect(CleanerController.isLikelyMediaPath('/DCIM/a.jpg'), true);
    expect(CleanerController.isLikelyMediaPath('/DCIM/a.HEIC'), true);
    expect(CleanerController.isLikelyMediaPath('/Movies/v.mp4'), true);
    expect(CleanerController.isLikelyMediaPath('/Music/t.flac'), true);
    expect(CleanerController.isLikelyMediaPath('/Download/app.apk'), false);
    expect(CleanerController.isLikelyMediaPath('/cache/index.tmp'), false);
  });

  test('TrashResult and SqueezeResult parse safety fields', () {
    final tr = TrashResult.fromMap({
      'ok': true,
      'trashedCount': 2,
      'trashedPaths': ['/a.jpg', '/b.jpg'],
      'skippedPaths': ['/c.tmp'],
    });
    expect(tr.ok, true);
    expect(tr.trashedCount, 2);
    expect(tr.skippedPaths, ['/c.tmp']);

    final sq = SqueezeResult.fromMap({
      'success': true,
      'originalBytes': 4000,
      'compressedBytes': 1500,
      'outputPath': '/out.webp',
      'originalPath': '/src.jpg',
      'exifPreserved': false,
      'needsTrashOriginal': true,
    });
    expect(sq.savedBytes, 2500);
    expect(sq.originalPath, '/src.jpg');
    expect(sq.exifPreserved, false);
    expect(sq.needsTrashOriginal, true);
  });

  test('trashMediaByPathsDetailed degrades cleanly without plugin', () async {
    final bridge = NativeStorageBridge();
    final res = await bridge.trashMediaByPathsDetailed(['/a.jpg', '/b.png']);
    expect(res.ok, false);
    expect(res.trashedCount, 0);
    expect(res.skippedPaths, ['/a.jpg', '/b.png']);
  });
}
