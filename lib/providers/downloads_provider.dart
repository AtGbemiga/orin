import 'package:flutter/foundation.dart';

import '../models/yt_stream_track.dart';
import '../services/ytmusic_stream_service.dart';

class DownloadsProvider extends ChangeNotifier {
  DownloadsProvider({YtmusicStreamService? service})
      : _service = service ?? YtmusicStreamService();

  final YtmusicStreamService _service;

  List<({YtStreamTrack track, String url})> _items = [];
  bool _isLoading = false;
  String? _error;

  List<({YtStreamTrack track, String url})> get items =>
      List.unmodifiable(_items);
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isEmpty => !_isLoading && _items.isEmpty;

  Future<void> refresh() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _service.fetchDownloads();
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}
