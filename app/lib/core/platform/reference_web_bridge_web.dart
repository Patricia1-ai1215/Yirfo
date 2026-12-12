// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:convert';
import 'dart:html' as html;

typedef ReferenceMessageHandler = void Function(String message);

void Function() registerReferenceWebBridge(ReferenceMessageHandler onMessage) {
  final subscription = html.window.onMessage.listen((event) {
    final data = event.data;
    if (data is Map &&
        data['source'] == 'yirfo_reference_screen' &&
        data['payload'] is Map) {
      onMessage(jsonEncode(data['payload']));
    }
  });
  return subscription.cancel;
}
