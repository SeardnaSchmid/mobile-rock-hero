# Debugging Guide for Mobile Rock Hero

Based on [Flutter's official debugging documentation](https://docs.flutter.dev/testing/code-debugging), here are the available debugging options:

## Quick Error Capture Methods

### 1. **Console Output (Easiest)**
When you run `flutter run`, errors automatically appear in the terminal. Simply:
- Copy the error text from your terminal
- Paste it here or save to a file

### 2. **Run with Verbose Logging**
```bash
flutter run -v
```
The `-v` flag provides verbose output with more details.

### 3. **Save Output to File**
```bash
flutter run 2>&1 | tee error_log.txt
```
This saves all output (including errors) to `error_log.txt`.

## Debugging Options Available

### A. **Error Reporting (Already Added)**
✅ **Enabled in `main.dart`**:
- `FlutterError.onError` - Catches Flutter framework errors
- `PlatformDispatcher.instance.onError` - Catches async/isolate errors
- Both print formatted error messages with stack traces

### B. **Debug Print Statements**
Use `debugPrint()` instead of `print()` - it's throttled and won't overflow:
```dart
debugPrint('Debug message here');
```

### C. **Widget Tree Debugging**
Add to your code to dump widget tree:
```dart
import 'package:flutter/widgets.dart';

// In your code:
debugDumpApp(); // Dumps entire widget tree
```

### D. **Render Tree Debugging**
Add to your code to dump render tree:
```dart
import 'package:flutter/rendering.dart';

// In your code:
debugDumpRenderTree(); // Dumps render tree
```

### E. **Layout Debugging**
Enable visual layout debugging:
```dart
import 'package:flutter/rendering.dart';

void main() {
  debugPaintSizeEnabled = true; // Shows widget boundaries
  runApp(const MyApp());
}
```

This shows:
- All boxes with bright teal borders
- Padding as blue boxes
- Alignment with yellow arrows
- Spacers in gray

### F. **Frame Debugging**
Add frame banners to see frame timing:
```dart
import 'package:flutter/scheduler.dart';

void main() {
  debugPrintBeginFrameBanner = true;
  debugPrintEndFrameBanner = true;
  runApp(const MyApp());
}
```

### G. **Performance Overlay**
Enable performance overlay in MaterialApp:
```dart
MaterialApp(
  showPerformanceOverlay: true, // Shows FPS and frame timing
  // ... rest of config
)
```

### H. **Timeline Tracing**
For performance debugging:
```dart
import 'dart:developer';

Timeline.startSync('operation name');
// Your code here
Timeline.finishSync();
```

Then view in DevTools Timeline.

### I. **Stack Traces on Demand**
Print stack traces anywhere:
```dart
import 'package:flutter/foundation.dart';

debugPrintStack(); // Prints current stack trace
```

## Recommended Approach for Your Error

1. **First, try running with verbose output:**
   ```bash
   flutter run -v
   ```

2. **If that doesn't show enough, enable the debug flags in main.dart:**
   - Error handlers are already added ✅
   - You can add `debugPaintSizeEnabled = true` if it's a layout issue
   - You can add `showPerformanceOverlay: true` if it's a performance issue

3. **For async errors**, check the console - they're now being caught and printed

4. **Copy the full error output** - it should now include:
   - The error message
   - The stack trace
   - Formatted with clear separators (═══════)

## Quick Commands

```bash
# Run with verbose output
flutter run -v

# Run and save output to file
flutter run 2>&1 | tee debug_output.txt

# Run on specific device
flutter run -d chrome    # Web
flutter run -d linux     # Linux desktop
flutter run -d android    # Android

# Check for issues
flutter analyze
flutter doctor -v
```

## What to Share

When reporting an error, include:
1. The full error message
2. The stack trace (if available)
3. What you were doing when it happened
4. Which platform (web/Android/Linux/etc.)
5. Flutter version (`flutter --version`)

The error handlers I added will format this information clearly in the console output.


