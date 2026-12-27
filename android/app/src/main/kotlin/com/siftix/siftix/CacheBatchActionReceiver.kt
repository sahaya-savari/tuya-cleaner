package com.siftix.siftix

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Handles explicit controls on the notification for a user-started cache batch. */
class CacheBatchActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            CacheClearAccessibilityService.ACTION_RETRY ->
                CacheClearAccessibilityService.retryCurrent(context.applicationContext)
            CacheClearAccessibilityService.ACTION_SKIP ->
                CacheClearAccessibilityService.skipCurrent(context.applicationContext)
            CacheClearAccessibilityService.ACTION_STOP ->
                CacheClearAccessibilityService.stopBatch(context.applicationContext)
        }
    }
}
