// lib/widgets/music_tile.dart
import 'package:flutter/material.dart';
import '../models/music_model.dart';

class MusicTile extends StatelessWidget {
  final Music music;
  final VoidCallback onTap;
  final VoidCallback onDownload;
  final VoidCallback? onRemoveDownload;
  final bool isDownloading;

  const MusicTile({
    super.key,
    required this.music,
    required this.onTap,
    required this.onDownload,
    this.onRemoveDownload,
    this.isDownloading = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.grey[800],
          borderRadius: BorderRadius.circular(8),
          image: music.thumbnail.isNotEmpty
              ? DecorationImage(
                  image: NetworkImage(music.thumbnail),
                  fit: BoxFit.cover,
                )
              : null,
        ),
        child: music.thumbnail.isEmpty
            ? Icon(Icons.music_note, color: Colors.grey[600])
            : null,
      ),
      title: Text(
        music.title,
        style: const TextStyle(fontWeight: FontWeight.w500),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${music.artist} • ${music.duration} ${music.isDownloaded ? "✓" : ""}',
        style: TextStyle(
          color: music.isDownloaded ? Colors.green[400] : Colors.grey[400],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (music.isDownloaded) ...[
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: onRemoveDownload,
              color: Colors.red[300],
              iconSize: 20,
            ),
          ],
          if (music.youtubeUrl.isNotEmpty && !music.isDownloaded)
            Tooltip(
              message: 'URL available',
              child: Icon(Icons.link, color: Colors.blue[300], size: 16),
            ),
          if (isDownloading)
            const SizedBox(
              width: 24,
              height: 24,
              child: Padding(
                padding: EdgeInsets.all(2),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: Icon(
                music.isDownloaded ? Icons.play_arrow : Icons.download,
                color: music.isDownloaded
                    ? Theme.of(context).primaryColor
                    : Colors.orange[300],
              ),
              onPressed: music.isDownloaded ? onTap : onDownload,
              tooltip: music.isDownloaded ? 'Play' : 'Download audio',
            ),
        ],
      ),
      onTap: music.isDownloaded ? onTap : null,
      isThreeLine: false,
    );
  }
}
