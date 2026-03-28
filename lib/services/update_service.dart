import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

/// Manages in-app update prompts for Android using Google Play In-App Updates API.
/// On iOS, update prompts are handled separately (e.g., Siren in native code).
class UpdateService {
  static final UpdateService shared = UpdateService._();
  UpdateService._();

  /// Check for available updates and prompt the user if one exists.
  /// Uses flexible update (non-blocking) for minor updates.
  Future<void> checkForUpdate() async {
    if (!Platform.isAndroid) return;

    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        if (info.immediateUpdateAllowed) {
          // For critical updates, use immediate (blocking) update
          // For now, prefer flexible (non-blocking) update
        }
        if (info.flexibleUpdateAllowed) {
          await InAppUpdate.startFlexibleUpdate();
          await InAppUpdate.completeFlexibleUpdate();
          debugPrint('UpdateService: Flexible update started');
        }
      }
    } catch (e) {
      // Update check may fail on non-Play devices or during development
      debugPrint('UpdateService: Update check failed: $e');
    }
  }
}
