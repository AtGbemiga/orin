import '../config/stream_server_config.dart';

class YtStreamTrack {
  final String videoId;
  final String title;
  final String artist;
  final String? album;
  final String? duration;
  final String? thumbnail;

  // ADD THIS:
  final String? localPath;

  const YtStreamTrack({
    required this.videoId,
    required this.title,
    required this.artist,
    this.album,
    this.duration,
    this.thumbnail,
    this.localPath, // ADD THIS
  });

  factory YtStreamTrack.fromJson(Map<String, dynamic> json) {
    return YtStreamTrack(
      videoId: json['videoId'] as String,
      title: json['title'] as String? ?? 'Unknown',
      artist: json['artist'] as String? ?? 'Unknown',
      album: json['album'] as String?,
      duration: json['duration'] as String?,
      thumbnail: json['thumbnail'] as String?,
      // Read the local path from the JSON sidecar
      localPath: json['playUrl'] as String?,
    );
  }

  // If localPath exists, use it. Otherwise, fallback to the network URL.
  String get playUrl =>
      localPath ?? '${StreamServerConfig.baseUrl}/ytmusic/play/$videoId';
}
