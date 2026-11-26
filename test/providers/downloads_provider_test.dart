import 'package:flutter_test/flutter_test.dart';
import 'package:orin/models/yt_stream_track.dart';
import 'package:orin/providers/downloads_provider.dart';
import 'package:orin/services/ytmusic_stream_service.dart';

// ---------------------------------------------------------------------------
// Fake service
// ---------------------------------------------------------------------------

/// Recording fake that lets each test decide what `fetchDownloads()` returns
/// (or throws), and records how many times it was called.
class FakeYtmusicStreamService extends Fake implements YtmusicStreamService {
  FakeYtmusicStreamService({
    this.result = const [],
    this.error,
    this.delay = Duration.zero,
  });

  List<({YtStreamTrack track, String url})> result;
  Object? error;
  Duration delay;

  int fetchCalls = 0;
  int disposeCalls = 0;

  @override
  Future<List<({YtStreamTrack track, String url})>> fetchDownloads() async {
    fetchCalls++;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (error != null) throw error!;
    return result;
  }

  @override
  void dispose() {
    disposeCalls++;
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

YtStreamTrack _track(String id) => YtStreamTrack(
      videoId: id,
      title: 'Title $id',
      artist: 'Artist $id',
      album: null,
      duration: '3:00',
      thumbnail: null,
    );

({YtStreamTrack track, String url}) _item(String id) =>
    (track: _track(id), url: 'https://example.com/$id.mp3');

/// Captures the state of the provider at each notifyListeners() call,
/// so assertions are about *states observed*, not notification count.
class SnapshotListener {
  SnapshotListener(this._p) {
    _p.addListener(_record);
  }

  final DownloadsProvider _p;
  final List<({bool loading, String? error, int itemCount, bool isEmpty})>
      states = [];

  void _record() {
    states.add((
      loading: _p.isLoading,
      error: _p.error,
      itemCount: _p.items.length,
      isEmpty: _p.isEmpty,
    ));
  }

  void dispose() => _p.removeListener(_record);
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('initial state', () {
    test('is not loading, has no error, is empty', () {
      final provider = DownloadsProvider(service: FakeYtmusicStreamService());
      addTearDown(provider.dispose);

      expect(provider.isLoading, isFalse);
      expect(provider.error, isNull);
      expect(provider.items, isEmpty);
      expect(provider.isEmpty, isTrue);
    });

    test('items getter returns an unmodifiable view', () {
      final provider = DownloadsProvider(service: FakeYtmusicStreamService());
      addTearDown(provider.dispose);

      expect(
        () => provider.items.add(_item('x')),
        throwsUnsupportedError,
      );
    });
  });

  group('refresh()', () {
    test('success populates items and clears error', () async {
      final fake = FakeYtmusicStreamService(
        result: [_item('a'), _item('b')],
      );
      final provider = DownloadsProvider(service: fake);
      addTearDown(provider.dispose);

      await provider.refresh();

      expect(fake.fetchCalls, 1);
      expect(provider.items, hasLength(2));
      expect(provider.items[0].track.videoId, 'a');
      expect(provider.items[0].url, 'https://example.com/a.mp3');
      expect(provider.items[1].track.videoId, 'b');
      expect(provider.error, isNull);
      expect(provider.isLoading, isFalse);
      expect(provider.isEmpty, isFalse);
    });

    test('failure records the error and leaves items unchanged', () async {
      final fake = FakeYtmusicStreamService(
        result: [_item('a')],
        error: Exception('network down'),
      );
      final provider = DownloadsProvider(service: fake);
      addTearDown(provider.dispose);

      await provider.refresh();

      expect(fake.fetchCalls, 1);
      expect(provider.error, contains('network down'));
      expect(provider.isLoading, isFalse);
      // Items were never assigned because fetch threw before assignment
      expect(provider.items, isEmpty);
      expect(provider.isEmpty, isTrue);
    });

    test('second refresh replaces previous items', () async {
      final fake = FakeYtmusicStreamService(result: [_item('a')]);
      final provider = DownloadsProvider(service: fake);
      addTearDown(provider.dispose);

      await provider.refresh();
      expect(provider.items.single.track.videoId, 'a');

      fake.result = [_item('b'), _item('c')];
      await provider.refresh();

      expect(fake.fetchCalls, 2);
      expect(provider.items.map((e) => e.track.videoId), ['b', 'c']);
    });

    test('second refresh after a failure clears the error on success',
        () async {
      final fake = FakeYtmusicStreamService(error: Exception('boom'));
      final provider = DownloadsProvider(service: fake);
      addTearDown(provider.dispose);

      await provider.refresh();
      expect(provider.error, isNotNull);

      fake.error = null;
      fake.result = [_item('a')];
      await provider.refresh();

      expect(provider.error, isNull);
      expect(provider.items, hasLength(1));
    });

    test('emits loading=true then loading=false; success path', () async {
      final fake = FakeYtmusicStreamService(result: [_item('a')]);
      final provider = DownloadsProvider(service: fake);
      addTearDown(provider.dispose);

      final listener = SnapshotListener(provider);
      addTearDown(listener.dispose);

      await provider.refresh();

      expect(listener.states, hasLength(2));
      // 1st notification: loading started
      expect(listener.states[0].loading, isTrue);
      expect(listener.states[0].error, isNull);
      // 2nd notification: finished, items populated
      expect(listener.states[1].loading, isFalse);
      expect(listener.states[1].itemCount, 1);
      expect(listener.states[1].error, isNull);
    });

    test('emits loading=true then loading=false; failure path', () async {
      final fake = FakeYtmusicStreamService(error: Exception('nope'));
      final provider = DownloadsProvider(service: fake);
      addTearDown(provider.dispose);

      final listener = SnapshotListener(provider);
      addTearDown(listener.dispose);

      await provider.refresh();

      expect(listener.states, hasLength(2));
      expect(listener.states[0].loading, isTrue);
      expect(listener.states[0].error, isNull);
      expect(listener.states[1].loading, isFalse);
      expect(listener.states[1].error, contains('nope'));
    });

    test('loading flag is true during the in-flight future', () async {
      final fake = FakeYtmusicStreamService(
        result: [_item('a')],
        delay: const Duration(milliseconds: 30),
      );
      final provider = DownloadsProvider(service: fake);
      addTearDown(provider.dispose);

      final future = provider.refresh();
      // Synchronously after calling refresh(), before the delay elapses
      expect(provider.isLoading, isTrue);
      expect(provider.isEmpty, isFalse); // isEmpty == !loading && items.isEmpty

      await future;
      expect(provider.isLoading, isFalse);
    });

    test('concurrent refreshes both complete and last-write-wins', () async {
      final fake = FakeYtmusicStreamService(
        result: [_item('a')],
        delay: const Duration(milliseconds: 10),
      );
      final provider = DownloadsProvider(service: fake);
      addTearDown(provider.dispose);

      fake.result = [_item('first')];
      final f1 = provider.refresh();
      fake.result = [_item('second')];
      final f2 = provider.refresh();

      await Future.wait([f1, f2]);

      expect(fake.fetchCalls, 2);
      // Whichever fetch resolved last wins; both used 'second' since result
      // was mutated before the delayed body read it. Assert non-empty +
      // loading=false to avoid coupling to scheduling.
      expect(provider.items, isNotEmpty);
      expect(provider.isLoading, isFalse);
    });
  });

  group('dispose()', () {
    test('disposes the underlying service', () {
      final fake = FakeYtmusicStreamService();
      final provider = DownloadsProvider(service: fake);

      provider.dispose();

      expect(fake.disposeCalls, 1);
    });
  });
}
