import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import '../utils/logger.dart';

/// Service for handling permissions
class PermissionService {
  /// Request microphone permission
  /// Returns true if granted, false otherwise
  Future<bool> requestMicrophonePermission() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        final status = await Permission.microphone.request();
        return status.isGranted;
      }
      // Web doesn't need explicit permission request
      return true;
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'PermissionService.requestMicrophonePermission');
      return false;
    }
  }
}

