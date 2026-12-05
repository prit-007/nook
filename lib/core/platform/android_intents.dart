import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A normalised Android intent (share target, deep link) delivered to Dart.
class AndroidIntentPayload {
  const AndroidIntentPayload({
    this.action,
    this.text,
    this.subject,
    this.title,
    this.uris = const [],
  });

  final String? action;
  final String? text;
  final String? subject;
  final String? title;
  final List<String> uris;

  bool get isShare =>
      action == 'android.intent.action.SEND' ||
      action == 'android.intent.action.SEND_MULTIPLE';

  bool get hasContent => (text?.trim().isNotEmpty ?? false) || uris.isNotEmpty;

  static AndroidIntentPayload fromMap(Map<dynamic, dynamic> map) {
    return AndroidIntentPayload(
      action: map['action'] as String?,
      text: map['text'] as String?,
      subject: map['subject'] as String?,
      title: map['title'] as String?,
      uris: (map['uris'] as List?)?.cast<String>() ?? const [],
    );
  }
}

/// Bridges Android intents (share target, deep links) into Dart.
class AndroidIntentService {
  const AndroidIntentService();

  static const MethodChannel _channel = MethodChannel('com.nook/intents');
  static const EventChannel _events = EventChannel('com.nook/intents/events');

  /// The intent the activity was launched with, if any.
  Future<AndroidIntentPayload?> initialIntent() async {
    if (kIsWeb) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getInitialIntent',
      );
      if (raw == null) return null;
      return AndroidIntentPayload.fromMap(raw);
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Intents delivered while the app is already running.
  Stream<AndroidIntentPayload> get intents => _events
      .receiveBroadcastStream()
      .map((event) => AndroidIntentPayload.fromMap(
            Map<dynamic, dynamic>.from(event as Map),
          ))
      .handleError((_) {});
}
