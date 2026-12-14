package com.creatorlens.app.camera

import android.content.Context
import android.os.Build
import android.os.PowerManager
import com.creatorlens.app.ThermalLevel

object ThermalMapper {
    fun fromAndroidThermalStatus(status: Int): ThermalLevel {
        return when (status) {
            PowerManager.THERMAL_STATUS_NONE,
            PowerManager.THERMAL_STATUS_LIGHT -> ThermalLevel.NOMINAL
            PowerManager.THERMAL_STATUS_MODERATE -> ThermalLevel.MODERATE
            PowerManager.THERMAL_STATUS_SEVERE -> ThermalLevel.SERIOUS
            PowerManager.THERMAL_STATUS_CRITICAL,
            PowerManager.THERMAL_STATUS_EMERGENCY,
            PowerManager.THERMAL_STATUS_SHUTDOWN -> ThermalLevel.CRITICAL
            else -> ThermalLevel.NOMINAL
        }
    }
}

class ThermalMonitor(
    context: Context,
    private val onThermalChanged: (ThermalLevel) -> Unit,
) {
    private val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
    private var listener: PowerManager.OnThermalStatusChangedListener? = null

    fun currentLevel(): ThermalLevel {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ThermalMapper.fromAndroidThermalStatus(powerManager.currentThermalStatus)
        } else {
            ThermalLevel.NOMINAL
        }
    }

    fun start() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && listener == null) {
            val l = PowerManager.OnThermalStatusChangedListener { status ->
                onThermalChanged(ThermalMapper.fromAndroidThermalStatus(status))
            }
            listener = l
            powerManager.addThermalStatusListener(l)
        }
    }

    fun stop() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            listener?.let {
                try {
                    powerManager.removeThermalStatusListener(it)
                } catch (_: Throwable) {
                }
            }
            listener = null
        }
    }
}
