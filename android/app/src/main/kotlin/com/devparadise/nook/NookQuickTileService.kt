package com.devparadise.nook

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/**
 * Quick-settings tile that opens the floating quick-write card.
 */
class NookQuickTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        updateTile()
    }

    override fun onTileAdded() {
        super.onTileAdded()
        updateTile()
    }

    override fun onClick() {
        super.onClick()
        val intent = Intent(this, QuickCaptureActivity::class.java).apply {
            putExtra(NookWidgetContract.EXTRA_CAPTURE_TYPE, NookWidgetContract.CAPTURE_TYPE_TEXT)
            putExtra(QuickCaptureActivity.EXTRA_SOURCE, "tile")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        val pendingIntent = PendingIntent.getActivity(this, 0, intent, flags)
        @Suppress("DEPRECATION")
        startActivityAndCollapse(pendingIntent)
    }

    private fun updateTile() {
        val tile = qsTile ?: return
        tile.label = getString(R.string.nook_tile_label)
        tile.icon = android.graphics.drawable.Icon.createWithResource(this, R.drawable.ic_widget_note)
        tile.state = Tile.STATE_INACTIVE
        tile.updateTile()
    }
}
