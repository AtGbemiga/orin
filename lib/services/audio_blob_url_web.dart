import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Build a same-origin object URL so HTML audio can play bytes fetched with
/// custom headers (ngrok skip, auth). Direct stream URLs cannot send those.
String createAudioBlobUrl(List<int> bytes, String mimeType) {
  final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final blob = web.Blob(
    [data.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  return web.URL.createObjectURL(blob);
}

void revokeAudioBlobUrl(String url) {
  web.URL.revokeObjectURL(url);
}
