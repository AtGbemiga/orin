/// Stub — blob URLs are only available on web.
String createAudioBlobUrl(List<int> bytes, String mimeType) {
  throw UnsupportedError('Audio blob URLs are only supported on web');
}

void revokeAudioBlobUrl(String url) {}
