import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Launch arguments handed to the floating quick-write card.
///
/// The activity runs in its own Flutter engine, so the arguments travel over
/// a dedicated method channel.
class QuickCaptureLaunchArgs {
  const QuickCaptureLaunchArgs({
    this.type = 'text',
    this.source,
    this.noteId,
    this.sharedText,
    this.sharedUris = const [],
  });

  /// Note type to create: `text`, `checklist`, `doodle`, `voice`, `reminder`.
  final String type;

  /// Where the capture was launched from: `widget`, `shortcut`, `tile`.
  final String? source;

  /// Note to jump to instead of creating a new one.
  final String? noteId;

  /// Text shared into Nook from another app.
  final String? sharedText;

  /// Content URIs shared into Nook from another app.
  final List<String> sharedUris;

  bool get isEmpty => type.isEmpty && sharedText == null && sharedUris.isEmpty;

  /// Reads the launch arguments, or returns `null` when the app was not
  /// started by the quick-capture activity.
  static Future<QuickCaptureLaunchArgs?> tryRead() async {
    if (kIsWeb) return null;
    try {
      final raw = await const MethodChannel('com.nook/quick_capture')
          .invokeMapMethod<String, dynamic>('getLaunchArgs');
      if (raw == null) return null;
      return QuickCaptureLaunchArgs(
        type: raw['type'] as String? ?? 'text',
        source: raw['source'] as String?,
        noteId: raw['noteId'] as String?,
        sharedText: raw['sharedText'] as String?,
        sharedUris: (raw['sharedUris'] as List?)?.cast<String>() ?? const [],
      );
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Hands a `nook://` deep link to the main app, e.g. to open a freshly
  /// created doodle note in the editor.
  static Future<bool> launch(String uri) async {
    if (kIsWeb) return false;
    try {
      await const MethodChannel('com.nook/quick_capture')
          .invokeMethod<void>('launch', {'uri': uri});
      return true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
