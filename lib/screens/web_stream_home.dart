import 'package:flutter/material.dart';
import 'package:orin/screens/downloads_screen.dart';
import '../services/ytm_auth_storage.dart';
import '../widgets/ytm_auth_dialog.dart';
import '../widgets/global_player.dart'; // Make sure to create this file
import 'stream_screen.dart';

/// Web-only shell: streaming and private playlists (no local library / download).
class WebStreamHome extends StatefulWidget {
  const WebStreamHome({super.key});

  @override
  State<WebStreamHome> createState() => _WebStreamHomeState();
}

class _WebStreamHomeState extends State<WebStreamHome> {
  bool _hasAuth = false;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _refreshAuth();
    YtmAuthStorage.syncSessionFromStorage();
  }

  Future<void> _refreshAuth() async {
    final has = await YtmAuthStorage.hasAuth;
    if (mounted) setState(() => _hasAuth = has);
  }

  Future<void> _openAuth() async {
    final saved = await showYtmAuthDialog(context);
    if (saved == true) {
      await _refreshAuth();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Browser credentials saved')),
      );
    } else if (saved == false) {
      await _refreshAuth();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            // Fixed-width title slot so the nav tabs never move.
            SizedBox(
              width: 220,
              child: Text(
                _tabIndex == 0 ? 'Ẹrọ orin — Wá' : 'Ẹrọ orin — Ìkójọpọ̀',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            const SizedBox(width: 16),
            _NavTab(
              label: 'Wá',
              icon: Icons.search,
              selected: _tabIndex == 0,
              onTap: () => setState(() => _tabIndex = 0),
            ),
            const SizedBox(width: 4),
            _NavTab(
              label: 'Ìkójọpọ̀',
              icon: Icons.library_music_outlined,
              selectedIcon: Icons.library_music,
              selected: _tabIndex == 1,
              onTap: () => setState(() => _tabIndex = 1),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Browser credentials',
            icon: Icon(
              _hasAuth ? Icons.verified_user : Icons.login,
              color: _hasAuth ? Colors.greenAccent : null,
            ),
            onPressed: _openAuth,
          ),
        ],
      ),
      // Wrap the body in a Stack to overlay the player
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _tabIndex,
              children: const [
                StreamScreen(showPlaylistLoader: true),
                DownloadsScreen(),
              ],
            ),
          ),
          // Global Player positioned at the bottom of the screen
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GlobalPlayer(),
          ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final effectiveIcon = selected ? (selectedIcon ?? icon) : icon;
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(
        effectiveIcon,
        size: 20,
        color: selected ? colors.primary : colors.onSurfaceVariant,
      ),
      label: Text(
        label,
        style: TextStyle(
          color: selected ? colors.primary : colors.onSurfaceVariant,
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        backgroundColor:
            selected ? colors.primary.withValues(alpha: 0.12) : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }
}
