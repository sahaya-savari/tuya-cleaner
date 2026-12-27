package com.siftix.siftix

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class UserAppControlPolicyTest {
    private val ownPackage = "com.siftix.siftix"

    @Test
    fun allowsOrdinaryInstalledUserAppForValidUser() {
        assertTrue(
            UserAppControlPolicy.isAllowedTarget(
                packageName = "com.example.reader",
                ownPackageName = ownPackage,
                isSystemApp = false,
                userId = 0
            )
        )
    }

    @Test
    fun rejectsMalformedOwnSystemAndProtectedPackages() {
        fun allowed(packageName: String, isSystemApp: Boolean = false, protected: Set<String> = emptySet()) =
            UserAppControlPolicy.isAllowedTarget(
                packageName = packageName,
                ownPackageName = ownPackage,
                isSystemApp = isSystemApp,
                userId = 0,
                protectedPackages = protected
            )

        assertFalse(allowed("../example.reader"))
        assertFalse(allowed(ownPackage))
        assertFalse(allowed("com.android.settings", isSystemApp = true))
        assertFalse(allowed("com.example.launcher", protected = setOf("com.example.launcher")))
        assertFalse(allowed("com.example.keyboard", protected = setOf("com.example.keyboard")))
    }

    @Test
    fun rejectsInvalidAndroidUserIds() {
        assertFalse(
            UserAppControlPolicy.isAllowedTarget(
                packageName = "com.example.reader",
                ownPackageName = ownPackage,
                isSystemApp = false,
                userId = -1
            )
        )
        assertFalse(
            UserAppControlPolicy.isAllowedTarget(
                packageName = "com.example.reader",
                ownPackageName = ownPackage,
                isSystemApp = false,
                userId = 1000
            )
        )
    }
}
