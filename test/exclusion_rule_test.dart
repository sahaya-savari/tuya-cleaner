import 'package:flutter_test/flutter_test.dart';
import 'package:siftix/models/storage_models.dart';

void main() {
  group('ExclusionRule path-boundary matching', () {
    const rule = ExclusionRule(
      id: 'documents',
      pathPrefix: '/Documents',
      note: 'Protect personal documents',
    );

    test('matches the exact protected directory', () {
      expect(rule.matches('/Documents'), isTrue);
    });

    test('matches descendants using either separator style', () {
      expect(rule.matches('/Documents/tax/2026.pdf'), isTrue);
      expect(rule.matches(r'\Documents\Tax\2026.pdf'), isTrue);
    });

    test('does not match a sibling with a common textual prefix', () {
      expect(rule.matches('/Documents-old/notes.txt'), isFalse);
    });

    test('does not match when the protected name appears mid-path', () {
      expect(rule.matches('/Backup/Documents/notes.txt'), isFalse);
    });

    test('disabled rules never match', () {
      expect(rule.copyWith(enabled: false).matches('/Documents/a.txt'), isFalse);
    });

    test('matches relative rules only as exact path segments', () {
      const relative = ExclusionRule(
        id: 'chrome',
        pathPrefix: 'chrome',
        note: 'Ambiguous legacy rule',
      );
      expect(relative.matches('/Android/data/com.android.chrome/cache'), isFalse);\n      expect(relative.matches('/Android/data/chrome/cache'), isTrue);
    });

    test('is case sensitive on Android file paths', () {\n      expect(rule.matches('/documents/file.txt'), isFalse);\n    });\n\n    test('rejects traversal paths conservatively', () {\n      expect(rule.matches('/Documents/../Pictures/photo.jpg'), isTrue);\n    });\n\n    test('normalizes trailing and repeated separators', () {
      const normalized = ExclusionRule(
        id: 'downloads',
        pathPrefix: '/Downloads///',
        note: 'Protect downloads',
      );
      expect(normalized.matches('/Downloads/file.zip'), isTrue);
    });
  });
}
