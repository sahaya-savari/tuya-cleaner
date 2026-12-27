import 'package:material_ui/material_ui.dart';

import '../theme/siftix_theme.dart';

enum DeviceType { androidPhone, iPhone, tablet, sdCard }

extension DeviceTypeX on DeviceType {
  String get label {
    switch (this) {
      case DeviceType.androidPhone:
        return 'Android';
      case DeviceType.iPhone:
        return 'iPhone';
      case DeviceType.tablet:
        return 'Tablet';
      case DeviceType.sdCard:
        return 'SD Card';
    }
  }

  IconData get icon {
    switch (this) {
      case DeviceType.androidPhone:
        return Icons.phone_android_rounded;
      case DeviceType.iPhone:
        return Icons.phone_iphone_rounded;
      case DeviceType.tablet:
        return Icons.tablet_mac_rounded;
      case DeviceType.sdCard:
        return Icons.sd_card_rounded;
    }
  }
}

enum CleanupCategoryId { cache, corpses, duplicates, largeMedia, residuals }

extension CleanupCategoryIdX on CleanupCategoryId {
  String get title {
    switch (this) {
      case CleanupCategoryId.cache:
        return 'App Cache';
      case CleanupCategoryId.corpses:
        return 'Leftovers';
      case CleanupCategoryId.duplicates:
        return 'Duplicates';
      case CleanupCategoryId.largeMedia:
        return 'Large Media';
      case CleanupCategoryId.residuals:
        return 'Temp & APKs';
    }
  }

  String get subtitle {
    switch (this) {
      case CleanupCategoryId.cache:
        return 'Reclaimable browser & social cache files.';
      case CleanupCategoryId.corpses:
        return 'Orphaned folders from uninstalled apps.';
      case CleanupCategoryId.duplicates:
        return 'Exact copies of photos and downloads.';
      case CleanupCategoryId.largeMedia:
        return 'Heavy videos & archived screen captures.';
      case CleanupCategoryId.residuals:
        return 'Old installers, crash logs, & thumbnails.';
    }
  }

  IconData get icon {
    switch (this) {
      case CleanupCategoryId.cache:
        return Icons.cached_rounded;
      case CleanupCategoryId.corpses:
        return Icons.folder_delete_rounded;
      case CleanupCategoryId.duplicates:
        return Icons.filter_none_rounded;
      case CleanupCategoryId.largeMedia:
        return Icons.video_file_rounded;
      case CleanupCategoryId.residuals:
        return Icons.cleaning_services_rounded;
    }
  }

  Color get tint {
    switch (this) {
      case CleanupCategoryId.cache:
        return const Color(0xFFF97316);
      case CleanupCategoryId.corpses:
        return const Color(0xFF1A1A1A);
      case CleanupCategoryId.duplicates:
        return const Color(0xFF16A34A);
      case CleanupCategoryId.largeMedia:
        return const Color(0xFF2563EB);
      case CleanupCategoryId.residuals:
        return const Color(0xFF7C3AED);
    }
  }

  Color tintFor(SiftixPalette palette) {
    switch (this) {
      case CleanupCategoryId.cache:
        return palette.orange;
      case CleanupCategoryId.corpses:
        return palette.inkSecondary;
      case CleanupCategoryId.duplicates:
        return palette.green;
      case CleanupCategoryId.largeMedia:
        return palette.blue;
      case CleanupCategoryId.residuals:
        return palette.danger;
    }
  }
}

enum TaskStatus { inProgress, upcoming, completed }

extension TaskStatusX on TaskStatus {
  String get label {
    switch (this) {
      case TaskStatus.inProgress:
        return 'In Progress';
      case TaskStatus.upcoming:
        return 'Upcoming';
      case TaskStatus.completed:
        return 'Completed';
    }
  }

  Color get accentColor {
    switch (this) {
      case TaskStatus.inProgress:
        return const Color(0xFFF97316);
      case TaskStatus.upcoming:
        return const Color(0xFF1A1A1A);
      case TaskStatus.completed:
        return const Color(0xFF16A34A);
    }
  }

  Color accentColorFor(SiftixPalette palette) {
    switch (this) {
      case TaskStatus.inProgress:
        return palette.orange;
      case TaskStatus.upcoming:
        return palette.inkSecondary;
      case TaskStatus.completed:
        return palette.green;
    }
  }
}

enum ScanPhase { idle, scanning, ready, cleaning }

class CleanupItem {
  const CleanupItem({
    required this.id,
    required this.category,
    required this.name,
    required this.path,
    required this.sizeMb,
    int? sizeBytes,
    required this.safeToClean,
    required this.lastModified,
    this.selected = true,
    this.cleaned = false,
  }) : sizeBytes = sizeBytes ?? (sizeMb * 1024 * 1024);

  final String id;
  final CleanupCategoryId category;
  final String name;
  final String path;
  final int sizeMb;
  final int sizeBytes;
  final bool safeToClean;
  final String lastModified;
  final bool selected;
  final bool cleaned;

  CleanupItem copyWith({bool? selected, bool? cleaned}) {
    return CleanupItem(
      id: id,
      category: category,
      name: name,
      path: path,
      sizeMb: sizeMb,
      sizeBytes: sizeBytes,
      safeToClean: safeToClean,
      lastModified: lastModified,
      selected: selected ?? this.selected,
      cleaned: cleaned ?? this.cleaned,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'selected': selected,
    'cleaned': cleaned,
  };

  Map<String, dynamic> toFullJson() => {
    'id': id,
    'category': category.name,
    'name': name,
    'path': path,
    'sizeMb': sizeMb,
    'sizeBytes': sizeBytes,
    'safeToClean': safeToClean,
    'lastModified': lastModified,
    'selected': selected,
    'cleaned': cleaned,
  };

  factory CleanupItem.fromJson(Map<String, dynamic> json) {
    final sizeMb = (json['sizeMb'] as num?)?.toInt() ?? 0;
    return CleanupItem(
      id: (json['id'] as String?) ?? '',
      category: CleanupCategoryId.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => CleanupCategoryId.residuals,
      ),
      name: (json['name'] as String?) ?? 'Item',
      path: (json['path'] as String?) ?? '',
      sizeMb: sizeMb,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? (sizeMb * 1024 * 1024),
      safeToClean: (json['safeToClean'] as bool?) ?? false,
      lastModified: (json['lastModified'] as String?) ?? '',
      selected: (json['selected'] as bool?) ?? false,
      cleaned: (json['cleaned'] as bool?) ?? false,
    );
  }
}

class ScheduleTask {
  const ScheduleTask({
    required this.id,
    required this.deviceId,
    required this.title,
    required this.description,
    required this.dayIndex,
    required this.startHour,
    required this.endHour,
    required this.timeRange,
    required this.status,
    required this.categories,
    this.expanded = false,
  });

  final String id;
  final String deviceId;
  final String title;
  final String description;
  final int dayIndex; // 0 = Mon .. 6 = Sun
  final int startHour; // e.g., 9, 12, 14, 19
  final int endHour;
  final String timeRange;
  final TaskStatus status;
  final List<CleanupCategoryId> categories;
  final bool expanded;

  ScheduleTask copyWith({TaskStatus? status, bool? expanded}) {
    return ScheduleTask(
      id: id,
      deviceId: deviceId,
      title: title,
      description: description,
      dayIndex: dayIndex,
      startHour: startHour,
      endHour: endHour,
      timeRange: timeRange,
      status: status ?? this.status,
      categories: categories,
      expanded: expanded ?? this.expanded,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'deviceId': deviceId,
    'title': title,
    'description': description,
    'dayIndex': dayIndex,
    'startHour': startHour,
    'endHour': endHour,
    'timeRange': timeRange,
    'status': status.name,
    'categories': categories.map((e) => e.name).toList(),
    'expanded': expanded,
  };

  factory ScheduleTask.fromJson(Map<String, dynamic> json) {
    return ScheduleTask(
      id: json['id'] as String,
      deviceId: json['deviceId'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      dayIndex: json['dayIndex'] as int,
      startHour: json['startHour'] as int,
      endHour: json['endHour'] as int,
      timeRange: json['timeRange'] as String,
      status: TaskStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => TaskStatus.upcoming,
      ),
      categories: (json['categories'] as List<dynamic>)
          .map(
            (e) => CleanupCategoryId.values.firstWhere(
              (c) => c.name == e,
              orElse: () => CleanupCategoryId.cache,
            ),
          )
          .toList(),
      expanded: (json['expanded'] as bool?) ?? false,
    );
  }
}

class DeviceProfile {
  const DeviceProfile({
    required this.id,
    required this.name,
    required this.type,
    required this.totalStorageGb,
    required this.usedStorageGb,
    required this.lastScanLabel,
    required this.reclaimedTotalMb,
    required this.weeklyBars,
    required this.trendPercent,
    required this.items,
  });

  final String id;
  final String name;
  final DeviceType type;
  final double totalStorageGb;
  final double usedStorageGb;
  final String lastScanLabel;
  final int reclaimedTotalMb;
  final List<double> weeklyBars; // 0..1 heights for dot matrix chart
  final double trendPercent;
  final List<CleanupItem> items;

  int get reclaimableMb => items
      .where((item) => !item.cleaned)
      .fold(0, (sum, item) => sum + item.sizeMb);

  int get reclaimableBytes => items
      .where((item) => !item.cleaned)
      .fold(0, (sum, item) => sum + item.sizeBytes);

  int get selectedMb => items
      .where((item) => !item.cleaned && item.selected)
      .fold(0, (sum, item) => sum + item.sizeMb);

  int get selectedBytes => items
      .where((item) => !item.cleaned && item.selected)
      .fold(0, (sum, item) => sum + item.sizeBytes);

  double get usedRatio => (usedStorageGb / totalStorageGb).clamp(0.0, 1.0);

  DeviceProfile copyWith({
    double? usedStorageGb,
    String? lastScanLabel,
    int? reclaimedTotalMb,
    List<double>? weeklyBars,
    double? trendPercent,
    List<CleanupItem>? items,
  }) {
    return DeviceProfile(
      id: id,
      name: name,
      type: type,
      totalStorageGb: totalStorageGb,
      usedStorageGb: usedStorageGb ?? this.usedStorageGb,
      lastScanLabel: lastScanLabel ?? this.lastScanLabel,
      reclaimedTotalMb: reclaimedTotalMb ?? this.reclaimedTotalMb,
      weeklyBars: weeklyBars ?? this.weeklyBars,
      trendPercent: trendPercent ?? this.trendPercent,
      items: items ?? this.items,
    );
  }
}

class ExclusionRule {
  const ExclusionRule({
    required this.id,
    required this.pathPrefix,
    required this.note,
    this.enabled = true,
    this.moduleScopes,
  });

  final String id;
  final String pathPrefix;
  final String note;
  final bool enabled;

  /// Null means this rule applies to every module (legacy and explicit all).
  final Set<String>? moduleScopes;

  bool appliesTo(String? moduleId) =>
      moduleId == null ||
      moduleScopes == null ||
      moduleScopes!.contains(moduleId);

  bool matches(String path) {
    if (!enabled) return false;
    final rawRule = pathPrefix.trim().replaceAll('\\', '/');
    final rawPath = path.trim().replaceAll('\\', '/');
    if (rawRule.isEmpty || rawPath.isEmpty) return false;
    // Reject traversal attempts safely by treating them as protected.
    if (rawPath.split('/').contains('..')) return true;

    final rule = rawRule.replaceAll(RegExp(r'/+$'), '').toLowerCase();
    final normPath = rawPath.replaceAll(RegExp(r'/+$'), '').toLowerCase();
    if (rule.isEmpty || normPath.isEmpty) return false;

    final segments = normPath.split('/').where((s) => s.isNotEmpty).toList();
    if (rule.startsWith('/')) {
      // Match absolute prefix OR relative storage suffix (e.g. /Documents matches /storage/emulated/0/Documents/a.pdf)
      return normPath == rule ||
          normPath.startsWith('$rule/') ||
          normPath.contains('$rule/') ||
          normPath.endsWith(rule);
    }
    if (rule.contains('/')) {
      return normPath.contains('/$rule/') || normPath.endsWith('/$rule');
    }
    return segments.contains(rule);
  }

  ExclusionRule copyWith({bool? enabled, Set<String>? moduleScopes}) {
    return ExclusionRule(
      id: id,
      pathPrefix: pathPrefix,
      note: note,
      enabled: enabled ?? this.enabled,
      moduleScopes: moduleScopes ?? this.moduleScopes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'pathPrefix': pathPrefix,
    'note': note,
    'enabled': enabled,
    if (moduleScopes != null) 'moduleScopes': moduleScopes!.toList()..sort(),
  };

  factory ExclusionRule.fromJson(Map<String, dynamic> json) {
    return ExclusionRule(
      id: json['id'] as String,
      pathPrefix: json['pathPrefix'] as String,
      note: (json['note'] as String?) ?? '',
      enabled: (json['enabled'] as bool?) ?? true,
      moduleScopes: (json['moduleScopes'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toSet(),
    );
  }
}
