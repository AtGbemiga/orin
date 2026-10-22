import 'package:flutter/material.dart';

import '../models/yt_stream_track.dart';

class StreamTrackTile extends StatelessWidget {
  final YtStreamTrack track;
  final bool isActive;
  final bool isPlaying;
  final VoidCallback onTap;

  const StreamTrackTile({
    super.key,
    required this.track,
    required this.isActive,
    required this.isPlaying,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _Thumbnail(url: track.thumbnail),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      subtitle: Text(
        [
          track.artist,
          if (track.duration != null) track.duration,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Icon(
        isActive && isPlaying ? Icons.pause_circle_filled : Icons.play_circle,
        color: isActive ? Theme.of(context).colorScheme.primary : null,
      ),
      onTap: onTap,
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final String? url;

  const _Thumbnail({this.url});

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    if (url == null || url!.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.grey.shade800,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Icon(Icons.music_note, size: 28),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          color: Colors.grey.shade800,
          child: const Icon(Icons.music_note, size: 28),
        ),
      ),
    );
  }
}
