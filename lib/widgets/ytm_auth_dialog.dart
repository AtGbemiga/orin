import 'package:flutter/material.dart';

import '../services/ytm_auth_storage.dart';

/// Paste browser headers JSON from `ytmusicapi setup` (browser auth).
Future<bool?> showYtmAuthDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (context) => const _YtmAuthDialog(),
  );
}

class _YtmAuthDialog extends StatefulWidget {
  const _YtmAuthDialog();

  @override
  State<_YtmAuthDialog> createState() => _YtmAuthDialogState();
}

class _YtmAuthDialogState extends State<_YtmAuthDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await YtmAuthStorage.saveHeadersJson(_controller.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _clear() async {
    await YtmAuthStorage.clear();
    if (!mounted) return;
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Browser credentials'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Run ytmusicapi browser setup on your machine and paste the '
              'headers JSON here (Cookie, User-Agent, etc.). No OAuth client id.',
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLines: 12,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '{"cookie": "...", "user-agent": "..."}',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : _clear, child: const Text('Clear')),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
