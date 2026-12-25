package com.siftix.siftix;

/**
 * Privileged AIDL interface executed inside Shizuku's UserService process (shell UID 2000).
 * Uses pure Java/Kotlin File APIs rather than shell command string concatenation.
 * Note: transaction code 16777114 maps to Shizuku's destroy transaction (16777115).
 */
interface ITuyaShizukuService {
    void destroy() = 16777114;

    /** Returns JSON array of {path, name, sizeBytes, isDirectory} for direct children. */
    String listChildren(String dirPath);

    /** Computes recursive size of a directory with depth & symlink guards. */
    long dirSizeBytes(String path);

    /** Returns JSON array of {packageName, path, sizeBytes} for non-empty Android/data/<pkg>/cache dirs. */
    String scanAndroidDataCaches(String exclusionsJson);

    /** Returns JSON array of {name, path, sizeBytes} for orphaned Android/{data,obb,media}/<pkg> dirs. */
    String scanOrphanedAndroidDirs(String installedPackagesJson, String exclusionsJson);

    /**
     * Deletes verified paths under /storage/*/Android/{data,obb,media}/ only.
     * Safety guard: inside Android/data/<pkg>/..., only permits deleting the `cache` subdir
     * (never deletes an installed app's `files/` or `databases/`), and refuses protected prefixes.
     * Returns JSON {deletedPaths: [...], failedPaths: [...], freedBytes: long}.
     */
    String deleteAndroidPaths(String pathsJson, String exclusionsJson, String installedPackagesJson);

    /** Force-stops an app using Runtime.exec with argument array (no shell interpolation). */
    boolean forceStopPackage(String packageName);

    /**
     * Runs Android's built-in `pm trim-caches 99999G` with argument array (no root, no shell injection)
     * to silently clear internal caches of background apps without touching user data/logins.
     */
    boolean trimAllCaches();
}
