import 'package:flutter/foundation.dart';

/// General-purpose error logging utility
/// Logs errors to console with consistent formatting
class Logger {
  /// Log an error with optional context and stack trace
  /// 
  /// [error] - The error object
  /// [context] - Optional context string describing where the error occurred
  /// [stackTrace] - Optional stack trace
  static void logError(
    dynamic error, {
    String? context,
    StackTrace? stackTrace,
  }) {
    if (!kDebugMode) return;
    
    debugPrint('═══════════════════════════════════════════════════════════');
    if (context != null) {
      debugPrint('ERROR in $context: $error');
    } else {
      debugPrint('ERROR: $error');
    }
    if (stackTrace != null) {
      debugPrint('STACK TRACE: $stackTrace');
    }
    debugPrint('═══════════════════════════════════════════════════════════');
  }

  /// Log an error from a catch block
  /// Automatically extracts stack trace if available
  static void logCatch(
    dynamic error,
    StackTrace? stackTrace, {
    String? context,
  }) {
    logError(error, context: context, stackTrace: stackTrace);
  }
}

