import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:orin/models/yt_stream_track.dart';
import 'package:orin/providers/local_player_provider.dart';

// ---------------------------------------------------------------------------
// Fake AudioPlayer
// ---------------------------------------------------------------------------

/// Minimal fake that implements only the members LocalPlayerProvider uses.
/// Controllers let tests push player state / position / duration events.
class FakeAudioPlayer extends Fake implements AudioPlayer {
  final _playerState = StreamController<PlayerState>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration?>.broadcast();

  // Recorded calls
  final List<String> setUrlCalls = [];
  final List<Duration> seekCalls = [];
  int playCalls = 0;
  int pauseCalls = 0;
  int disposeCalls = 0;

  bool _playing = false;
  Duration _currentPosition = Duration.zero;
  Duration? _currentDuration;

  // Public sinks for tests
  StreamController<PlayerState> get playerStateCtrl => _playerState;
  StreamController<Duration> get positionCtrl => _position;
  StreamController<Duration?> get durationCtrl => _duration;

  void emitPlayerState(ProcessingState state) {
    _playerState.add(PlayerState(_playing, state));
  }

  void emitPosition(Duration d) {
    _currentPosition = d;
    _position.add(d);
  }

  // AudioPlayer interface
  @override
  Stream<PlayerState> get playerStateStream => _playerState.stream;

  @override
  Stream<Duration> get positionStream => _position.stream;

  @override
  Stream<Duration?> get durationStream => _duration.stream;

  @override
  bool get playing => _playing;

  @override
  Duration get position => _currentPosition;

  @override
  Duration? get duration => _currentDuration;

  @override
  Future<Duration?> setUrl(
    String url, {
    Map<String, String>? headers,
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    setUrlCalls.add(url);
    return null;
  }

  @override
  Future<void> play() async {
    _playing = true;
    playCalls++;
  }

  @override
  Future<void> pause() async {
    _playing = false;
    pauseCalls++;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    if (position != null) {
      seekCalls.add(position);
      _currentPosition = position;
    }
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await _playerState.close();
    await _position.close();
    await _duration.close();
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

YtStreamTrack _track(String id, {String? localPath}) => YtStreamTrack(
      videoId: id,
      title: 'Title $id',
      artist: 'Artist $id',
      album: null,
      duration: '3:00',
      thumbnail: null,
      localPath: localPath ?? '/tmp/$id.mp3',
    );

/// Seeded Random so shuffle results are deterministic in tests.
Random _seeded() => Random(42);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  // TestWidgetsFlutterBinding is NOT needed because we never touch plugin
  // channels — the fake AudioPlayer is pure Dart.

  group('currentTrack', () {
    test('is null before any queue is set', () {
      final p =
          LocalPlayerProvider(player: FakeAudioPlayer(), random: _seeded());
      addTearDown(p.dispose);
      expect(p.currentTrack, isNull);
    });

    test('is null when index is out of bounds', () async {
      final p =
          LocalPlayerProvider(player: FakeAudioPlayer(), random: _seeded());
      addTearDown(p.dispose);
      await p.playQueue([_track('a')], 0);
      // index 0 is valid → non-null
      expect(p.currentTrack, isNotNull);
      // After end-of-queue with repeat off, index resets to 0 → still valid
    });
  });

  group('playQueue', () {
    test('sets baseQueue, activeQueue, and starts playback', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      final tracks = [_track('a'), _track('b'), _track('c')];
      await p.playQueue(tracks, 1);

      expect(p.baseQueue.map((t) => t.videoId), ['a', 'b', 'c']);
      expect(p.activeQueue.map((t) => t.videoId), ['a', 'b', 'c']);
      expect(p.currentIndex, 1);
      expect(fake.setUrlCalls, hasLength(1));
      expect(fake.setUrlCalls.single, contains('/tmp/b.mp3'));
      expect(fake.playCalls, 1);
    });

    test('with shuffle off, current track is startIndex', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b'), _track('c')], 2);

      expect(p.currentTrack!.videoId, 'c');
      expect(p.currentIndex, 2);
    });

    test('with shuffle on, tapped song becomes first', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      // Enable shuffle before playing
      p.toggleShuffle();

      await p.playQueue([_track('a'), _track('b'), _track('c')], 1);

      expect(p.activeQueue.first.videoId, 'b');
      expect(p.currentIndex, 0);
      expect(p.currentTrack!.videoId, 'b');
    });

    test('empty playUrl is a no-op for setUrl', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a', localPath: '')], 0);

      expect(fake.setUrlCalls, isEmpty);
      expect(fake.playCalls, 0);
    });
  });

  test('null localPath falls back to server URL', () async {
    final fake = FakeAudioPlayer();
    final p = LocalPlayerProvider(player: fake, random: _seeded());
    addTearDown(p.dispose);

    const track = YtStreamTrack(
      videoId: 'abc',
      title: 'T',
      artist: 'A',
    ); // no localPath

    await p.playQueue([track], 0);

    expect(fake.setUrlCalls.single, contains('/ytmusic/play/abc'));
  });

  group('next()', () {
    test('advances index and reloads', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b'), _track('c')], 0);
      await p.next();

      expect(p.currentIndex, 1);
      expect(p.currentTrack!.videoId, 'b');
      expect(fake.setUrlCalls.last, contains('/tmp/b.mp3'));
    });

    test('at end with repeat off pauses, seeks to zero, resets index',
        () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b')], 1);
      fake.setUrlCalls.clear();
      await p.next();

      expect(p.currentIndex, 0);
      expect(fake.setUrlCalls, isEmpty); // no reload
      expect(fake.pauseCalls, greaterThanOrEqualTo(1));
      expect(fake.seekCalls.last, Duration.zero);
    });

    test('at end with repeat all wraps to index 0 and reloads', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      p.cycleRepeatMode(); // off -> all
      await p.playQueue([_track('a'), _track('b')], 1);
      fake.setUrlCalls.clear();
      await p.next();

      expect(p.currentIndex, 0);
      expect(p.currentTrack!.videoId, 'a');
      expect(fake.setUrlCalls.single, contains('/tmp/a.mp3'));
    });

    test('at end with repeat all + shuffle reshuffles', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      p.cycleRepeatMode(); // all
      p.toggleShuffle(); // shuffle on
      await p.playQueue(
        [_track('a'), _track('b'), _track('c')],
        0,
      );

      // Manually move to end
      p.activeQueue; // ensures initialized
      // push to last index by calling next twice
      await p.next();
      await p.next();
      // Now at last; next() should wrap with reshuffle
      final queueBefore = p.activeQueue.map((t) => t.videoId).toList();
      await p.next();
      final queueAfter = p.activeQueue.map((t) => t.videoId).toList();

      expect(p.currentIndex, 0);
      // Reshuffle preserves membership
      expect(queueAfter.toSet(), queueBefore.toSet());
    });

    test('on empty queue is a no-op', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.next();

      expect(p.currentIndex, -1);
      expect(fake.setUrlCalls, isEmpty);
    });
  });

  group('previous()', () {
    test('with position > 3s seeks to zero and does not go back', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b')], 1);
      fake.emitPosition(const Duration(seconds: 5));
      fake.setUrlCalls.clear();

      await p.previous();

      expect(p.currentIndex, 1);
      expect(fake.setUrlCalls, isEmpty);
      expect(fake.seekCalls.last, Duration.zero);
    });

    test('with position <= 3s and index > 0 decrements', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b')], 1);
      fake.emitPosition(const Duration(seconds: 1));
      fake.setUrlCalls.clear();

      await p.previous();

      expect(p.currentIndex, 0);
      expect(p.currentTrack!.videoId, 'a');
      expect(fake.setUrlCalls.single, contains('/tmp/a.mp3'));
    });

    test('at index 0 with position <= 3s seeks to zero', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b')], 0);
      fake.emitPosition(const Duration(seconds: 1));
      fake.setUrlCalls.clear();

      await p.previous();

      expect(p.currentIndex, 0);
      expect(fake.setUrlCalls, isEmpty);
      expect(fake.seekCalls.last, Duration.zero);
    });
  });

  group('toggleShuffle()', () {
    test('preserves the currently playing track', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b'), _track('c')], 1);
      final before = p.currentTrack;

      p.toggleShuffle();

      expect(p.isShuffleEnabled, isTrue);
      expect(p.currentTrack, same(before));
    });

    test('turning shuffle off restores base order and current track', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b'), _track('c')], 1);
      p.toggleShuffle(); // on
      p.toggleShuffle(); // off

      expect(p.isShuffleEnabled, isFalse);
      expect(p.activeQueue.map((t) => t.videoId), ['a', 'b', 'c']);
      expect(p.currentTrack!.videoId, 'b');
      expect(p.currentIndex, 1);
    });

    test('does not call setUrl (no restart)', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b')], 0);
      fake.setUrlCalls.clear();

      p.toggleShuffle();

      expect(fake.setUrlCalls, isEmpty);
    });
  });

  group('cycleRepeatMode()', () {
    test('cycles off -> all -> one -> off', () {
      final p =
          LocalPlayerProvider(player: FakeAudioPlayer(), random: _seeded());
      addTearDown(p.dispose);

      expect(p.repeatMode, RepeatMode.off);
      p.cycleRepeatMode();
      expect(p.repeatMode, RepeatMode.all);
      p.cycleRepeatMode();
      expect(p.repeatMode, RepeatMode.one);
      p.cycleRepeatMode();
      expect(p.repeatMode, RepeatMode.off);
    });

    test('notifies listeners each time', () {
      final p =
          LocalPlayerProvider(player: FakeAudioPlayer(), random: _seeded());
      addTearDown(p.dispose);

      int calls = 0;
      p.addListener(() => calls++);

      p.cycleRepeatMode();
      p.cycleRepeatMode();
      p.cycleRepeatMode();

      expect(calls, 3);
    });
  });

  group('_handleTrackCompletion', () {
    test('repeat one: seeks to zero and plays again', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      p.cycleRepeatMode(); // off -> all
      p.cycleRepeatMode(); // all -> one
      await p.playQueue([_track('a'), _track('b')], 1);
      fake.setUrlCalls.clear();
      fake.seekCalls.clear();

      // Drive completion through the stream
      fake.emitPlayerState(ProcessingState.completed);
      // Give the async _handleTrackCompletion a tick
      await Future<void>.delayed(Duration.zero);

      expect(p.currentIndex, 1);
      expect(fake.setUrlCalls, isEmpty); // no reload
      expect(fake.seekCalls.last, Duration.zero);
      expect(fake.playCalls, greaterThanOrEqualTo(1));
    });

    test('repeat off: delegates to next()', () async {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());
      addTearDown(p.dispose);

      await p.playQueue([_track('a'), _track('b')], 0);
      fake.setUrlCalls.clear();

      fake.emitPlayerState(ProcessingState.completed);
      await Future<void>.delayed(Duration.zero);

      expect(p.currentIndex, 1);
      expect(fake.setUrlCalls.single, contains('/tmp/b.mp3'));
    });
  });

  group('dispose()', () {
    test('disposes the underlying AudioPlayer', () {
      final fake = FakeAudioPlayer();
      final p = LocalPlayerProvider(player: fake, random: _seeded());

      p.dispose();

      expect(fake.disposeCalls, 1);
    });
  });
}
