import '../models/storage_models.dart';

/// Platform-agnostic repository contract.
/// Replace [SimulatedStorageRepository] with native Android SAF / iOS PhotoKit
/// implementations when wiring real filesystem access later.
abstract class StorageScannerRepository {
  List<DeviceProfile> loadInitialDevices();
  List<ScheduleTask> loadInitialSchedules();
}

/// Real-device starter repository with zero fabricated devices, sizes, or tasks.
/// Used by default on Android so every number shown comes from live native scans.
class RealDeviceRepository implements StorageScannerRepository {
  const RealDeviceRepository({this.deviceName = 'This Android Device'});

  final String deviceName;

  @override
  List<DeviceProfile> loadInitialDevices() {
    return [
      DeviceProfile(
        id: 'dev_live_android',
        name: deviceName,
        type: DeviceType.androidPhone,
        totalStorageGb: 1,
        usedStorageGb: 0,
        lastScanLabel: 'Not scanned yet — tap Scan now',
        reclaimedTotalMb: 0,
        weeklyBars: const [0.15, 0.15, 0.15, 0.15, 0.15, 0.15, 0.15, 0.15],
        trendPercent: 0.0,
        items: const [],
      ),
    ];
  }

  @override
  List<ScheduleTask> loadInitialSchedules() => const [];
}

class SimulatedStorageRepository implements StorageScannerRepository {
  @override
  List<DeviceProfile> loadInitialDevices() {
    return const [
      DeviceProfile(
        id: 'dev_pixel',
        name: 'Pixel 9 Pro',
        type: DeviceType.androidPhone,
        totalStorageGb: 256,
        usedStorageGb: 184.2,
        lastScanLabel: 'Today, 10:15 AM',
        reclaimedTotalMb: 3530,
        weeklyBars: [0.35, 0.58, 0.42, 0.85, 0.50, 0.72, 0.92, 0.64],
        trendPercent: 3.45,
        items: [
          CleanupItem(
            id: 'px_1',
            category: CleanupCategoryId.cache,
            name: 'Browser & WebView Cache',
            path: '/Android/data/com.android.chrome/cache',
            sizeMb: 840,
            safeToClean: true,
            lastModified: '2 hrs ago',
          ),
          CleanupItem(
            id: 'px_2',
            category: CleanupCategoryId.cache,
            name: 'Social Media Feed Cache',
            path: '/Android/data/com.social.app/cache/video',
            sizeMb: 1120,
            safeToClean: true,
            lastModified: 'Today',
          ),
          CleanupItem(
            id: 'px_3',
            category: CleanupCategoryId.corpses,
            name: 'Uninstalled Game Assets',
            path: '/Android/obb/com.studio.oldgame',
            sizeMb: 680,
            safeToClean: true,
            lastModified: '18 days ago',
          ),
          CleanupItem(
            id: 'px_4',
            category: CleanupCategoryId.duplicates,
            name: 'Burst Photo Duplicates (24)',
            path: '/DCIM/Camera/Burst_2026',
            sizeMb: 295,
            safeToClean: false,
            lastModified: '4 days ago',
            selected: false,
          ),
          CleanupItem(
            id: 'px_5',
            category: CleanupCategoryId.largeMedia,
            name: '4K Screen Recordings (5)',
            path: '/Movies/ScreenRecords',
            sizeMb: 1460,
            safeToClean: false,
            lastModified: '9 days ago',
            selected: false,
          ),
          CleanupItem(
            id: 'px_6',
            category: CleanupCategoryId.residuals,
            name: 'Old APK Installers & Logs',
            path: '/Download/apks_archive',
            sizeMb: 215,
            safeToClean: true,
            lastModified: '31 days ago',
          ),
        ],
      ),
      DeviceProfile(
        id: 'dev_sd',
        name: 'SD Card 128 GB',
        type: DeviceType.sdCard,
        totalStorageGb: 128,
        usedStorageGb: 96.8,
        lastScanLabel: 'Yesterday, 6:40 PM',
        reclaimedTotalMb: 2140,
        weeklyBars: [0.45, 0.30, 0.65, 0.52, 0.78, 0.40, 0.68, 0.88],
        trendPercent: 5.12,
        items: [
          CleanupItem(
            id: 'sd_1',
            category: CleanupCategoryId.residuals,
            name: 'DCIM .thumbnails Database',
            path: '/SDCard/DCIM/.thumbnails',
            sizeMb: 920,
            safeToClean: true,
            lastModified: 'Today',
          ),
          CleanupItem(
            id: 'sd_2',
            category: CleanupCategoryId.corpses,
            name: 'Orphaned Backup Folders',
            path: '/SDCard/Backups/legacy_2025',
            sizeMb: 540,
            safeToClean: true,
            lastModified: '42 days ago',
          ),
          CleanupItem(
            id: 'sd_3',
            category: CleanupCategoryId.duplicates,
            name: 'Duplicate Raw Photos (16)',
            path: '/SDCard/Photos/Travel',
            sizeMb: 610,
            safeToClean: false,
            lastModified: '11 days ago',
            selected: false,
          ),
          CleanupItem(
            id: 'sd_4',
            category: CleanupCategoryId.largeMedia,
            name: 'Drone Clip Drafts (3)',
            path: '/SDCard/Video/Exports',
            sizeMb: 2380,
            safeToClean: false,
            lastModified: '23 days ago',
            selected: false,
          ),
        ],
      ),
      DeviceProfile(
        id: 'dev_iphone',
        name: 'iPhone 16',
        type: DeviceType.iPhone,
        totalStorageGb: 128,
        usedStorageGb: 88.5,
        lastScanLabel: 'Today, 8:20 AM',
        reclaimedTotalMb: 1860,
        weeklyBars: [0.28, 0.50, 0.62, 0.44, 0.75, 0.60, 0.55, 0.78],
        trendPercent: 2.18,
        items: [
          CleanupItem(
            id: 'ip_1',
            category: CleanupCategoryId.cache,
            name: 'Safari Website Data',
            path: 'Library/Caches/Safari',
            sizeMb: 430,
            safeToClean: true,
            lastModified: '3 hrs ago',
          ),
          CleanupItem(
            id: 'ip_2',
            category: CleanupCategoryId.duplicates,
            name: 'Similar Screenshots (31)',
            path: 'Photos/Screenshots',
            sizeMb: 185,
            safeToClean: false,
            lastModified: '2 days ago',
            selected: false,
          ),
          CleanupItem(
            id: 'ip_3',
            category: CleanupCategoryId.largeMedia,
            name: 'Cached Offline Podcasts',
            path: 'Library/Media/Podcasts',
            sizeMb: 960,
            safeToClean: true,
            lastModified: '14 days ago',
          ),
        ],
      ),
      DeviceProfile(
        id: 'dev_tablet',
        name: 'Galaxy Tab S10',
        type: DeviceType.tablet,
        totalStorageGb: 512,
        usedStorageGb: 214.0,
        lastScanLabel: '3 days ago',
        reclaimedTotalMb: 4210,
        weeklyBars: [0.60, 0.48, 0.35, 0.70, 0.58, 0.80, 0.62, 0.74],
        trendPercent: 4.05,
        items: [
          CleanupItem(
            id: 'tb_1',
            category: CleanupCategoryId.cache,
            name: 'Streaming App Temp Clips',
            path: '/Android/data/com.stream.app/cache',
            sizeMb: 1620,
            safeToClean: true,
            lastModified: 'Yesterday',
          ),
          CleanupItem(
            id: 'tb_2',
            category: CleanupCategoryId.residuals,
            name: 'Sketch Export Temp Files',
            path: '/Documents/Exports/tmp',
            sizeMb: 340,
            safeToClean: true,
            lastModified: '8 days ago',
          ),
        ],
      ),
    ];
  }

  @override
  List<ScheduleTask> loadInitialSchedules() {
    return const [
      ScheduleTask(
        id: 'sch_1',
        deviceId: 'dev_pixel',
        title: 'Quick cache sweep',
        description:
            'Clears safe browser, social, and streaming temp caches before the workday begins.',
        dayIndex: 3, // Thu
        startHour: 9,
        endHour: 10,
        timeRange: '09:15 AM - 10:15 AM',
        status: TaskStatus.inProgress,
        categories: [CleanupCategoryId.cache, CleanupCategoryId.residuals],
      ),
      ScheduleTask(
        id: 'sch_2',
        deviceId: 'dev_pixel',
        title: 'Leftover folder check',
        description:
            'Scans Android/data and OBB directories for orphaned assets left behind after uninstalling apps.',
        dayIndex: 3,
        startHour: 12,
        endHour: 13,
        timeRange: '11:15 AM - 01:30 PM',
        status: TaskStatus.upcoming,
        categories: [CleanupCategoryId.corpses],
      ),
      ScheduleTask(
        id: 'sch_3',
        deviceId: 'dev_pixel',
        title: 'Deep SD card analysis',
        description:
            'Reviews duplicate photos, bloated .thumbnails databases, and old APK archives. Approval required before removing media.',
        dayIndex: 3,
        startHour: 14,
        endHour: 18,
        timeRange: '02:00 PM - 06:30 PM',
        status: TaskStatus.upcoming,
        categories: [
          CleanupCategoryId.duplicates,
          CleanupCategoryId.largeMedia,
          CleanupCategoryId.residuals,
        ],
        expanded: true,
      ),
      ScheduleTask(
        id: 'sch_4',
        deviceId: 'dev_pixel',
        title: 'Evening report sync',
        description:
            'Syncs reclaimed storage summary across all paired devices in Siftix.',
        dayIndex: 3,
        startHour: 19,
        endHour: 20,
        timeRange: '07:00 PM - 08:15 PM',
        status: TaskStatus.completed,
        categories: [CleanupCategoryId.cache],
      ),
      ScheduleTask(
        id: 'sch_5',
        deviceId: 'dev_sd',
        title: 'SD thumbnail purge',
        description:
            'Removes stale hidden thumbnail caches without touching original RAW or JPEG files.',
        dayIndex: 3,
        startHour: 10,
        endHour: 11,
        timeRange: '10:00 AM - 11:00 AM',
        status: TaskStatus.upcoming,
        categories: [CleanupCategoryId.residuals, CleanupCategoryId.corpses],
        expanded: true,
      ),
      ScheduleTask(
        id: 'sch_6',
        deviceId: 'dev_iphone',
        title: 'Safari & screenshot review',
        description:
            'Flags duplicate screenshots and clears temporary web cache safely.',
        dayIndex: 3,
        startHour: 15,
        endHour: 16,
        timeRange: '03:00 PM - 04:00 PM',
        status: TaskStatus.upcoming,
        categories: [CleanupCategoryId.cache, CleanupCategoryId.duplicates],
        expanded: true,
      ),
    ];
  }
}
