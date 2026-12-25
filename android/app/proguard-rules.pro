# Keep Shizuku API & UserService AIDL stubs intact under R8 shrinking
-keep class rikka.shizuku.** { *; }
-keep class com.siftix.siftix.TuyaShizukuService { *; }
-keep class com.siftix.siftix.ITuyaShizukuService { *; }
-keep class com.siftix.siftix.ITuyaShizukuService$Stub { *; }
-keep class com.siftix.siftix.ScheduledSweepJobService { *; }
