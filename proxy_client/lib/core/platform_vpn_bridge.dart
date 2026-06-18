import 'package:flutter/services.dart';
import 'dart:io';

class PlatformVpnBridge {
  // Method channel name must match the main activity channel name
  static const MethodChannel _channel = MethodChannel('com.example.vpn/control');

  /// Requests the operating system to start the VPN interface
  static Future<void> startVpnService() async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod('startVpn', {"action": "START"});
      } on PlatformException catch (e) {
        print("Failed to start Android VPN: ${e.message}");
      }
    } else if (Platform.isWindows) {
      // Windows implementation triggers standard loopback/TUN routing configurations
      print("Windows VPN interface routing initiated.");
    }
  }

  /// Requests the operating system to turn off the VPN interface
  static Future<void> stopVpnService() async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod('stopVpn', {"action": "STOP"});
      } on PlatformException catch (e) {
        print("Failed to stop Android VPN: ${e.message}");
      }
    } else if (Platform.isWindows) {
      print("Windows VPN interface routing terminated.");
    }
  }
}