import 'package:flutter/material.dart';
import 'package:orin/screens/downloads_screen.dart';
import '../services/ytm_auth_storage.dart';
import '../widgets/ytm_auth_dialog.dart';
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
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _tabIndex == 0 ? 'Ẹrọ orin — Wá' : 'Ẹrọ orin — Ìkójọpọ̀',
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
      body: IndexedStack(
        index: _tabIndex,
        children: const [
          StreamScreen(showPlaylistLoader: true),
          DownloadsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.search),
            selectedIcon: Icon(Icons.search),
            label: 'Wá',
          ),
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            selectedIcon: Icon(Icons.library_music),
            label: 'Ìkójọpọ̀',
          ),
        ],
      ),
    );
  }
}
