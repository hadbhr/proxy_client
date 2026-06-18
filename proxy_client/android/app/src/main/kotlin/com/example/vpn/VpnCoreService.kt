package com.example.vpn

import android.iterator.Network
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor

class VpnCoreService : VpnService() {

    private var vpnInterface: ParcelFileDescriptor? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == "START") {
            startVpnTunnel()
        } else if (action == "STOP") {
            stopVpnTunnel()
        }
        return START_STICKY
    }

    private fun startVpnTunnel() {
        // 1. Create a foreground notification so Android doesn't kill the app to save battery
        createNotificationChannel()
        val notification = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, "VPN_CHANNEL")
                .setContentTitle("Proxy Client Active")
                .setContentText("Your connection is secured with ultra-low battery consumption.")
                .setSmallIcon(android.R.drawable.ic_menu_compass)
                .build()
        } else {
            Notification.Builder(this)
                .setContentTitle("Proxy Client Active")
                .setSmallIcon(android.R.drawable.ic_menu_compass)
                .build()
        }
        startForeground(1, notification)

        // 2. Establish the actual system network device (TUN interface)
        val builder = Builder()
        vpnInterface = builder
            .addAddress("10.0.0.1", 24)
            .addRoute("0.0.0.0", 0) // Routes all internet traffic through our app
            .setSession("ProxyClientTunnel")
            .establish()
            
        // The file descriptor ID (vpnInterface!!.fd) is passed to the Go engine here
    }

    private fun stopVpnTunnel() {
        vpnInterface?.close()
        vpnInterface = null
        stopForeground(true)
        stopSelf()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "VPN_CHANNEL",
                "VPN Status Service",
                NotificationManager.IMPORTANCE_LOW // Low importance = keeps system quiet and saves power
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }
    }

    override fun onDestroy() {
        stopVpnTunnel()
        super.onDestroy()
    }
}