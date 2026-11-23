import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import '../config/stream_server_config.dart';
import '../models/yt_stream_track.dart';

class PlaylistProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _playlists = [];
  List<Map<String, dynamic>> get playlists => List.unmodifiable(_playlists);

  Future<Directory> _getPlaylistDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/OrinPlaylists');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> loadPlaylists() async {
    final dir = await _getPlaylistDir();
    final files = dir.listSync();
    _playlists.clear();
    for (final f in files) {
      if (f is File && f.path.endsWith('.json')) {
        final content = await f.readAsString();
        _playlists.add(jsonDecode(content));
      }
    }
    notifyListeners();
  }

  Future<void> createPlaylist(String name, List<String> videoIds) async {
    final dir = await _getPlaylistDir();
    final file = File('${dir.path}/$name.json');
    await file.writeAsString(jsonEncode({"name": name, "videoIds": videoIds}));

    // Sync to SeaweedFS backend
    try {
      final response = await http.post(
        Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/playlists'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({"name": name, "videoIds": videoIds}),
      );
      if (response.statusCode != 200) {
        throw Exception(
            'Server returned ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      // Log this error so you can see it in the Flutter console!
      debugPrint("Failed to sync playlist to server: $e");
      rethrow; // Optional: throw so the UI can show a snackbar if you want
    }

    await loadPlaylists();
  }

  Future<void> addSongToPlaylist(String playlistName, String videoId) async {
    final dir = await _getPlaylistDir();
    final file = File('${dir.path}/$playlistName.json');
    if (await file.exists()) {
      final data = jsonDecode(await file.readAsString());
      final List<String> ids = List<String>.from(data['videoIds'] ?? []);
      if (!ids.contains(videoId)) {
        ids.add(videoId);
        data['videoIds'] = ids;
        await file.writeAsString(jsonEncode(data));

        // Sync to backend
        try {
          await http.post(
            Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/playlists'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({"name": playlistName, "videoIds": ids}),
          );
        } catch (_) {}

        await loadPlaylists();
      }
    }
  }

  List<YtStreamTrack> getSongsForPlaylist(
      String playlistName, List<YtStreamTrack> allLocalSongs) {
    final playlist = _playlists.firstWhere((p) => p['name'] == playlistName,
        orElse: () => {});
    if (playlist.isEmpty) return [];
    final ids = List<String>.from(playlist['videoIds'] ?? []);
    return allLocalSongs.where((s) => ids.contains(s.videoId)).toList();
  }
}
