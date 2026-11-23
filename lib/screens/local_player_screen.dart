import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/local_player_provider.dart';

class LocalPlayerScreen extends StatelessWidget {
  const LocalPlayerScreen({super.key});

  String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildArtwork(String? thumbnailPath, double size) {
    if (thumbnailPath == null || thumbnailPath.isEmpty) {
      return Container(
        width: size,
        height: size,
        color: Colors.grey.shade800,
        child: Icon(Icons.music_note, size: size * 0.5),
      );
    }

    if (thumbnailPath.startsWith('http')) {
      return Image.network(thumbnailPath,
          width: size, height: size, fit: BoxFit.cover);
    } else {
      final file = File(thumbnailPath);
      if (!file.existsSync()) {
        return Container(
          width: size,
          height: size,
          color: Colors.grey.shade800,
          child: Icon(Icons.music_note, size: size * 0.5),
        );
      }
      return Image.file(file, width: size, height: size, fit: BoxFit.cover);
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<LocalPlayerProvider>();
    final track = player.currentTrack;

    if (track == null) {
      return const Scaffold(body: Center(child: Text('No track playing')));
    }

    final colors = Theme.of(context).colorScheme;
    final maxMs = player.duration.inMilliseconds > 0
        ? player.duration.inMilliseconds.toDouble()
        : 1.0;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nǹkan tí ń lọ'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            // Album Art (Large)
            Container(
              width: screenWidth * 0.75,
              height: screenWidth * 0.75,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: _buildArtwork(track.thumbnail, screenWidth * 0.75),
              ),
            ),
            const SizedBox(height: 32),

            // Track Info
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  Text(
                    track.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    track.artist,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 16, color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const Spacer(),

            // Seek Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  Slider(
                    value: player.position.inMilliseconds
                        .clamp(0, maxMs.toInt())
                        .toDouble(),
                    max: maxMs,
                    onChanged: (v) =>
                        player.seek(Duration(milliseconds: v.round())),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_format(player.position),
                            style: const TextStyle(fontSize: 12)),
                        Text(
                            player.duration.inMilliseconds > 0
                                ? _format(player.duration)
                                : '--:--',
                            style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Main Controls
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Shuffle
                IconButton(
                  iconSize: 28,
                  icon: Icon(Icons.shuffle,
                      color: player.isShuffleEnabled
                          ? colors.primary
                          : colors.onSurfaceVariant),
                  onPressed: player.toggleShuffle,
                ),
                // Previous
                IconButton(
                  iconSize: 42,
                  icon: const Icon(Icons.skip_previous),
                  onPressed: player.previous,
                ),
                // Play / Pause
                IconButton.filled(
                  iconSize: 64,
                  icon: Icon(player.isPlaying ? Icons.pause : Icons.play_arrow),
                  onPressed: player.togglePlayPause,
                ),
                // Next
                IconButton(
                  iconSize: 42,
                  icon: const Icon(Icons.skip_next),
                  onPressed: player.next,
                ),
                // Repeat
                IconButton(
                  iconSize: 28,
                  icon: Icon(
                    player.repeatMode == RepeatMode.one
                        ? Icons.repeat_one
                        : Icons.repeat,
                    color: player.repeatMode != RepeatMode.off
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),
                  onPressed: player.cycleRepeatMode,
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
