import 'package:flutter/material.dart';

import '../models/yt_stream_track.dart';

class StreamTrackTile extends StatelessWidget {
  final YtStreamTrack track;
  final bool isActive;
  final bool isPlaying;
  final VoidCallback onTap;

  // ---- download support ----
  final VoidCallback? onDownload;
  final bool isDownloading;
  final bool isDownloaded;

  const StreamTrackTile({
    super.key,
    required this.track,
    required this.isActive,
    required this.isPlaying,
    required this.onTap,
    this.onDownload,
    this.isDownloading = false,
    this.isDownloaded = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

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
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onDownload != null)
            _DownloadButton(
              isDownloading: isDownloading,
              isDownloaded: isDownloaded,
              onPressed: onDownload!,
            ),
          const SizedBox(width: 4),
          Icon(
            isActive && isPlaying
                ? Icons.pause_circle_filled
                : Icons.play_circle,
            color: isActive ? primary : null,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

/// Trailing download affordance: idle → spinner → done.
/// Once downloaded, the button is disabled (re-download is a no-op in provider).
class _DownloadButton extends StatelessWidget {
  final bool isDownloading;
  final bool isDownloaded;
  final VoidCallback onPressed;

  const _DownloadButton({
    required this.isDownloading,
    required this.isDownloaded,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (isDownloading) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    if (isDownloaded) {
      return IconButton(
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.download_done, color: Colors.greenAccent),
        tooltip: 'Downloaded',
        onPressed: null, // already downloaded — no-op
      );
    }

    return IconButton(
      visualDensity: VisualDensity.compact,
      icon: const Icon(Icons.download_outlined),
      tooltip: 'Download',
      onPressed: onPressed,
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
