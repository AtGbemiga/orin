import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _swUrl = '/__orin_audio/sw.js';
const _swScope = '/__orin_audio/';

bool _registering = false;
bool _registered = false;

/// Register the same-origin streaming proxy SW and push ngrok/auth config.
Future<void> ensureAudioStreamProxy({
  required String baseUrl,
  String authHeader = '',
}) async {
  final trimmedBase = baseUrl.replaceAll(RegExp(r'/+$'), '');
  if (trimmedBase.isEmpty) return;

  final container = web.window.navigator.serviceWorker;
  if (!_registered) {
    if (_registering) {
      await _waitUntilReady(container);
    } else {
      _registering = true;
      try {
        await container
            .register(_swUrl.toJS, web.RegistrationOptions(scope: _swScope))
            .toDart;
        await _waitUntilReady(container);
        _registered = true;
      } finally {
        _registering = false;
      }
    }
  }

  await _postConfig(container, trimmedBase, authHeader);
}

Future<void> _waitUntilReady(web.ServiceWorkerContainer container) async {
  await container.ready.toDart;
}

Future<void> _postConfig(
  web.ServiceWorkerContainer container,
  String baseUrl,
  String authHeader,
) async {
  final payload = <String, String>{
    'baseUrl': baseUrl,
    'authHeader': authHeader,
  }.jsify();

  final message = {'type': 'orin-config', 'payload': payload}.jsify();

  final ready = await container.ready.toDart;
  ready.active?.postMessage(message);

  final controller = container.controller;
  controller?.postMessage(message);
}

/// Same-origin URL handled by the service worker proxy (progressive stream).
String? localAudioProxyPlayUrl(String videoId) {
  final id = videoId.trim();
  if (id.isEmpty) return null;
  final origin = web.window.location.origin;
  return '$origin/__orin_audio/play/$id';
}
