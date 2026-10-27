// lib/screens/player_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/music_provider.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  double _volume = 1.0;

  @override
  Widget build(BuildContext context) {
    return Consumer<MusicProvider>(
      builder: (context, provider, child) {
        final music = provider.currentMusic;
        if (music == null) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.play_circle_outline,
                  size: 80,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  'Ko si orin ti ndun',
                  style: TextStyle(fontSize: 18, color: Colors.grey[400]),
                ),
                const SizedBox(height: 8),
                Text(
                  'Yan orin kan lati ile-ikawe rẹ',
                  style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                ),
              ],
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Album art
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  color: Colors.grey[800],
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                  image: music.thumbnail.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(music.thumbnail),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: music.thumbnail.isEmpty
                    ? Icon(Icons.music_note, size: 80, color: Colors.grey[600])
                    : null,
              ),

              const SizedBox(height: 32),

              // Song info
              Text(
                music.title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '${music.artist} • ${music.album}',
                style: TextStyle(fontSize: 16, color: Colors.grey[400]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              if (music.year > 0)
                Text(
                  music.year.toString(),
                  style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                ),

              const SizedBox(height: 16),

              // Playback controls
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.shuffle,
                      color: provider.shuffleOn
                          ? Colors.green[400]
                          : Colors.grey[400],
                    ),
                    onPressed: provider.toggleShuffle,
                    tooltip: 'Shuffle',
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.skip_previous, size: 32),
                    onPressed: () => provider.playPrevious(),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: Icon(
                        provider.isPlaying ? Icons.pause : Icons.play_arrow,
                        size: 32,
                        color: Colors.white,
                      ),
                      onPressed: () {
                        if (provider.isPlaying) {
                          provider.pauseMusic();
                        } else {
                          provider.resumeOrPlay();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    icon: const Icon(Icons.skip_next, size: 32),
                    onPressed: () => provider.playNext(),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(
                      provider.repeatMode == PlayerRepeatMode.one
                          ? Icons.repeat_one
                          : Icons.repeat,
                      color: provider.repeatMode == PlayerRepeatMode.off
                          ? Colors.grey[400]
                          : Colors.green[400],
                    ),
                    onPressed: provider.cycleRepeatMode,
                    tooltip: 'Repeat',
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Progress bar — stream-driven
              StreamBuilder<Duration>(
                stream: provider.positionStream,
                builder: (context, posSnap) {
                  final position = posSnap.data ?? Duration.zero;
                  return StreamBuilder<Duration?>(
                    stream: provider.durationStream,
                    builder: (context, durSnap) {
                      final duration = durSnap.data ?? Duration.zero;
                      final maxMs = duration.inMilliseconds.toDouble();
                      final posMs = maxMs > 0
                          ? position.inMilliseconds.clamp(0, maxMs).toDouble()
                          : 0.0;
                      return Column(
                        children: [
                          Slider(
                            value: posMs,
                            max: maxMs > 0 ? maxMs : 1.0,
                            onChanged: maxMs > 0
                                ? (value) => provider.seekMusic(
                                      Duration(milliseconds: value.toInt()),
                                    )
                                : null,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _formatDuration(position),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[400],
                                ),
                              ),
                              Text(
                                _formatDuration(duration),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[400],
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  );
                },
              ),

              const SizedBox(height: 24),

              // Volume control
              Row(
                children: [
                  IconButton(
                    icon: Icon(
                      provider.isMuted
                          ? Icons.volume_off
                          : (provider.volume < 0.5
                              ? Icons.volume_down
                              : Icons.volume_up),
                      color: provider.isMuted
                          ? Colors.orange[300]
                          : Colors.grey[400],
                    ),
                    onPressed: provider.toggleMute,
                    tooltip: provider.isMuted ? 'Unmute' : 'Mute',
                  ),
                  Expanded(
                    child: Slider(
                      value: provider.volume,
                      onChanged: (value) => provider.setVolume(value),
                      min: 0,
                      max: 1,
                    ),
                  ),
                ],
              ),
              // Download info
              if (!music.isDownloaded)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Not downloaded - press play to download',
                    style: TextStyle(color: Colors.orange[300], fontSize: 12),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return '${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds';
  }
}
