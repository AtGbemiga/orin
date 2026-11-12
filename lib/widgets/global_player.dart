import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/yt_stream_track.dart';
import '../providers/yt_stream_provider.dart';

class GlobalPlayer extends StatefulWidget {
  const GlobalPlayer({super.key});

  @override
  State<GlobalPlayer> createState() => _GlobalPlayerState();
}

class _GlobalPlayerState extends State<GlobalPlayer> {
  bool _expanded = true;

  String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<YtStreamProvider>();
    final track = provider.nowPlaying;

    // If no track is playing, render nothing.
    if (track == null) return const SizedBox.shrink();

    final total = provider.duration ?? Duration.zero;
    final maxMs =
        total.inMilliseconds > 0 ? total.inMilliseconds.toDouble() : 1.0;

    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding:
              EdgeInsets.fromLTRB(16, _expanded ? 8 : 4, 16, _expanded ? 8 : 4),
          child: _expanded
              ? _buildExpanded(provider, track, total, maxMs)
              : _buildCollapsed(provider, total, maxMs),
        ),
      ),
    );
  }

  Widget _buildExpanded(YtStreamProvider provider, YtStreamTrack track,
      Duration total, double maxMs) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey[400], fontSize: 13),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.keyboard_arrow_down),
              tooltip: 'Collapse',
              onPressed: () => setState(() => _expanded = false),
            ),
          ],
        ),
        Slider(
          value: provider.position.inMilliseconds
              .clamp(0, maxMs.toInt())
              .toDouble(),
          max: maxMs,
          onChanged: total.inMilliseconds > 0
              ? (v) => provider.seek(Duration(milliseconds: v.round()))
              : null,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_format(provider.position),
                style: const TextStyle(fontSize: 12)),
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    provider.isPlaying ? Icons.pause : Icons.play_arrow,
                  ),
                  onPressed: () => provider.togglePlayPause(),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.stop),
                  onPressed: () => provider.stop(),
                ),
              ],
            ),
            Text(
              total.inMilliseconds > 0 ? _format(total) : '--:--',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCollapsed(
      YtStreamProvider provider, Duration total, double maxMs) {
    return Row(
      children: [
        SizedBox(
          width: 76,
          child: Text(
            '${_format(provider.position)}/${total.inMilliseconds > 0 ? _format(total) : '--:--'}',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: const TextStyle(
              fontSize: 11,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
            ),
            child: Slider(
              value: provider.position.inMilliseconds
                  .clamp(0, maxMs.toInt())
                  .toDouble(),
              max: maxMs,
              onChanged: total.inMilliseconds > 0
                  ? (v) => provider.seek(Duration(milliseconds: v.round()))
                  : null,
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          padding: EdgeInsets.zero,
          icon: Icon(
            provider.isPlaying ? Icons.pause : Icons.play_arrow,
            size: 20,
          ),
          onPressed: () => provider.togglePlayPause(),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.keyboard_arrow_up, size: 20),
          tooltip: 'Expand',
          onPressed: () => setState(() => _expanded = true),
        ),
      ],
    );
  }
}
