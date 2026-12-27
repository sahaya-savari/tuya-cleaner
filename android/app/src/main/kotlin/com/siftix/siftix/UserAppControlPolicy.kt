package com.siftix.siftix

/** Shared fail-closed checks for optional user-app enable/disable actions. */
internal object UserAppControlPolicy {
    fun isAllowedTarget(
        packageName: String,
        ownPackageName: String,
        isSystemApp: Boolean,
        userId: Int,
        protectedPackages: Set<String> = emptySet()
    ): Boolean {
        return PathSafety.isLikelyPackageName(packageName) &&
            packageName != ownPackageName &&
            !isSystemApp &&
            packageName !in protectedPackages &&
            userId in 0..999
    }
}
