import 'package:file_picker/file_picker.dart';
import '../utils/logger.dart';

/// Service for picking audio files
class FilePickerService {
  /// Pick an audio file and return file data
  /// Returns null if user cancels or error occurs
  Future<FilePickerResult?> pickAudioFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'wav', 'm4a', 'aac'],
      );
      return result;
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'FilePickerService.pickAudioFile');
      return null;
    }
  }
}

