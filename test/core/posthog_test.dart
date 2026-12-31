import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/core/posthog.dart';

/// A store build that carries this file: above the release in the stores. The
/// number is the binary's, not this source tree's, and it is a *build-only*
/// bump on purpose: that is the shape a release often takes here, and it has
/// to be enough to turn analytics on.
const String _storeBuild = '1.1.0+17';

/// The release currently in the stores, per `kLiveStoreVersion`.
const String _liveVersion = '1.1.0+16';

/// Records what would have gone on the wire, without a socket.
class _FailingReadStorage extends MemoryPostHogStorage {
  @override
  String? read(String key) => throw StateError('preferences unreadable');
}

class _FailOnceStorage extends MemoryPostHogStorage {
  _FailOnceStorage() : super(<String, String>{'posthog.consent': 'true'});
  bool failed = false;

  @override
  Future<bool> write(String key, String value) async {
    if (!failed) {
      failed = true;
      return false;
    }
    return super.write(key, value);
  }
}

class _SlowWriteStorage extends MemoryPostHogStorage {
  _SlowWriteStorage() : super(<String, String>{'posthog.consent': 'true'});
  Completer<void>? gate;

  @override
  Future<bool> write(String key, String value) async {
    final Completer<void>? waiting = gate;
    if (waiting != null) await waiting.future;
    return super.write(key, value);
  }
}

class _FailingWriteStorage extends MemoryPostHogStorage {
  _FailingWriteStorage() : super(<String, String>{'posthog.consent': 'true'});
  bool failWrite = false;
  bool failDelete = false;

  @override
  Future<bool> write(String key, String value) async {
    if (failWrite) return false;
    return super.write(key, value);
  }

  @override
  Future<bool> delete(String key) async {
    if (failDelete) return false;
    return super.delete(key);
  }
}

class _FakeWire {
  final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];

  Future<bool> send(Uri endpoint, String body) async {
    bodies.add(jsonDecode(body) as Map<String, Object?>);
    return true;
  }

  List<Map<String, Object?>> get events => bodies
      .expand(
        (Map<String, Object?> b) =>
            (b['batch'] as List<dynamic>).cast<Map<String, Object?>>(),
      )
      .toList(growable: false);

  List<Map<String, Object?>> get properties => events
      .map((Map<String, Object?> e) => e['properties'] as Map<String, Object?>)
      .toList(growable: false);
}

PostHog _postHog(_FakeWire wire, {String key = 'phc_test'}) {
  return PostHog(
    apiKey: key,
    sender: wire.send,
    clock: () => DateTime.utc(2026, 11, 22, 12),
    newId: () => 'install-1',
  );
}

/// A cold start, with the installed native release a build would report. An
/// empty string stands for a platform that could not answer.
Future<void> _start(
  PostHog analytics, {
  PostHogStorage? storage,
  String nativeVersion = _storeBuild,
}) =>
    analytics.start(
      platform: 'android',
      locale: 'en',
      storage: storage ?? MemoryPostHogStorage(<String, String>{'posthog.consent': 'true'}),
      nativeVersion: nativeVersion,
    );

/// `version:` from pubspec.yaml, split the way `package_info_plus` reports it:
/// `1.1.0` and `16` are two fields there, one string here.
({String version, String build}) _pubspec() {
  final String pubspec = File('pubspec.yaml').readAsStringSync();
  final RegExpMatch? match = RegExp(
          r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+([0-9]+))?',
          multiLine: true)
      .firstMatch(pubspec);
  if (match == null) fail('pubspec.yaml has no version line');
  return (version: match.group(1)!, build: match.group(2) ?? '');
}

/// The release this tree builds, in the shape the gate compares.
String _pubspecRelease() =>
    postHogRelease(_pubspec().version, _pubspec().build)!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sends nothing when the project key is empty', () async {
    final _FakeWire wire = _FakeWire();
    final PostHog analytics = _postHog(wire, key: '');

    await _start(analytics);
    analytics.boardStarted(gameId: 'sudoku');
    analytics.capture('paywall_viewed');

    expect(analytics.active, isFalse);
    expect(wire.bodies, isEmpty);
  });

  test('sends nothing when the player switched it off', () async {
    final _FakeWire wire = _FakeWire();
    final MemoryPostHogStorage storage =
        MemoryPostHogStorage(<String, String>{'posthog.consent': 'false'});
    final PostHog analytics = _postHog(wire);
    await _start(analytics, storage: storage);
    analytics.boardStarted(gameId: 'sudoku');
    analytics.boardFinished(gameId: 'sudoku');

    expect(analytics.consent, isFalse);
    expect(wire.bodies, isEmpty);
  });

  test('the installed release decides, not this Dart code', () async {
    // New Dart code (this file) inside the release already in the stores: the
    // binary still says 1.1.0+16, so a Shorebird patch of it sends nothing.
    final _FakeWire wire = _FakeWire();
    final PostHog analytics = _postHog(wire);

    await _start(analytics, nativeVersion: _liveVersion);
    expect(analytics.active, isFalse);
    expect(analytics.nativeVersion, _liveVersion);
    analytics.capture('app_opened');
    expect(
      wire.bodies,
      isEmpty,
      reason: 'a patch of a live build must stay silent',
    );

    // The same version without its build number, which is what the first cut
    // of this gate compared: it can never be above the floor, so it is silent.
    // `postHogRelease` below pins the fields the platform really reports.
    await _start(analytics, nativeVersion: '1.1.0');
    expect(analytics.active, isFalse);
    analytics.capture('app_opened');
    expect(wire.bodies, isEmpty);

    // A build that predates this code, reported as such, is silent too.
    await _start(analytics, nativeVersion: '1.0.9+15');
    analytics.capture('app_opened');
    expect(wire.bodies, isEmpty);

    // A store build above the floor does send. Cleared first, so the only
    // event in the wire is the launch `start()` reports.
    wire.bodies.clear();
    await _start(analytics, nativeVersion: _storeBuild);
    await pumpEventQueue();
    expect(wire.bodies, hasLength(1));
    expect(wire.properties.single['app_version'], _storeBuild);
  });

  test('an unreadable installed release fails closed', () async {
    final _FakeWire wire = _FakeWire();
    final PostHog analytics = _postHog(wire);

    await _start(analytics, nativeVersion: '');

    expect(analytics.nativeVersion, isNull);
    expect(analytics.active, isFalse);
    analytics.capture('app_opened');
    expect(
      wire.bodies,
      isEmpty,
      reason: 'a release it cannot read is not a licence to send',
    );
  });

  test('versions compare numerically, not as strings', () {
    expect(PostHog.compareVersions('1.1.10', '1.1.9'), 1);
    expect(PostHog.compareVersions('1.1.0', '1.1.0'), 0);
    expect(PostHog.compareVersions('1.0.9', '1.1.0'), -1);
    expect(PostHog.compareVersions('1.1.0+16', '1.1.0'), 1);
    expect(PostHog.compareVersions('1.1.0+17', '1.1.0+16'), 1);
    expect(PostHog.compareVersions('1.1.0+16', '1.1.0+16'), 0);
  });

  test('the release comes from the two fields the platform reports', () {
    // `package_info_plus` splits the release: version and build number.
    expect(postHogRelease('1.1.0', '16'), '1.1.0+16');
    expect(postHogRelease('1.1.0', '17'), '1.1.0+17');
    expect(postHogRelease('1.1.0', ''), '1.1.0');
    expect(postHogRelease('', '16'), isNull);

    // A release that only bumps the build number must be able to turn
    // analytics on. This is the case that silently never sent before.
    expect(
      PostHog.compareVersions(
        postHogRelease('1.1.0', '17')!,
        kLiveStoreVersion,
      ),
      greaterThan(0),
    );
    expect(
      PostHog.compareVersions(
        postHogRelease('1.1.0', '16')!,
        kLiveStoreVersion,
      ),
      0,
    );
  });

  test('every payload carries the app, the platform and no personal keys',
      () async {
    final _FakeWire wire = _FakeWire();
    final PostHog analytics = _postHog(wire);
    await _start(analytics);
    analytics.boardStarted(gameId: 'sudoku', difficulty: 'easy');
    analytics.boardHinted();
    analytics.boardFinished(
      gameId: 'sudoku',
      difficulty: 'easy',
      elapsed: const Duration(seconds: 47),
      firstValue: true,
    );
    analytics.capture('contact_click', <String, Object?>{
      'email': 'someone@example.com',
      'player_name': 'Gus',
      'free_text': 'my answer was 42',
      'token': 'abc',
      'screen': 'settings',
    });
    await pumpEventQueue();

    final List<String> events = wire.events
        .map((Map<String, Object?> e) => e['event'] as String)
        .toList();
    expect(
      events,
      <String>[
        'app_opened',
        'puzzle_started',
        'puzzle_completed',
        'first_value',
        'contact_click',
      ],
    );

    for (final Map<String, Object?> properties in wire.properties) {
      expect(properties['app'], 'puzzlestack');
      expect(properties['platform'], 'android');
      expect(properties['app_version'], _storeBuild);
      expect(properties['locale'], 'en');
      expect(properties[r'$process_person_profile'], isFalse);
      for (final String key in properties.keys) {
        expect(postHogBlockedKey.hasMatch(key), isFalse, reason: key);
      }
    }

    final Map<String, Object?> completed = wire.properties[2];
    expect(completed['game_id'], 'sudoku');
    expect(completed['difficulty'], 'easy');
    expect(completed['duration_bucket'], '30_to_60s');
    expect(completed.containsKey('duration_ms'), isFalse);
    expect(completed['hints'], '1');
    expect(completed['assisted'], isFalse);

    final Map<String, Object?> contact = wire.properties[4];
    expect(contact['screen'], 'settings');
    expect(contact.containsKey('email'), isFalse);

    for (final Map<String, Object?> event in wire.events) {
      expect(event['distinct_id'], 'install-1');
      expect(event['timestamp'], '2026-11-22T12:00:00.000Z');
    }
  });

  test('the reportable version matches pubspec.yaml', () {
    expect(postHogBuildVersion, _pubspec().version);
    expect(_pubspecRelease().split('+').first, postHogBuildVersion);
  });

  test('the version in the stores cannot catch up with this tree', () {
    // The floor in the module is the release in the stores when it was
    // written. This tree is that release today (it cannot be inside a binary
    // already in review), so equality is the healthy state: the next build
    // number is the build that reports.
    expect(
      PostHog.compareVersions(_pubspecRelease(), kLiveStoreVersion),
      greaterThanOrEqualTo(0),
      reason: 'pubspec.yaml must not be below kLiveStoreVersion in '
          'lib/core/posthog.dart; that constant is bumped with a store '
          'release, not a patch',
    );
  });

  test('turning the switch off saves off, removes the id and sends nothing',
      () async {
    final _FakeWire wire = _FakeWire();
    final MemoryPostHogStorage storage = MemoryPostHogStorage(<String, String>{'posthog.consent': 'true'});
    final PostHog analytics = _postHog(wire);
    await _start(analytics, storage: storage);
    wire.bodies.clear();

    expect(await analytics.setConsent(false), isTrue);
    analytics.boardStarted(gameId: 'akari');

    expect(analytics.active, isFalse);
    expect(analytics.consent, isFalse);
    expect(storage.read('posthog.consent'), 'false');
    expect(storage.read('posthog.install_id'), isNull);
    expect(analytics.installId, isEmpty);
    expect(wire.bodies, isEmpty);
  });

  test('a failed consent read counts as off and is shown', () async {
    final _FakeWire wire = _FakeWire();
    final PostHog analytics = _postHog(wire);
    await _start(analytics, storage: _FailingReadStorage());
    analytics.capture('app_opened');

    expect(analytics.consent, isFalse);
    expect(analytics.consentProblem, isTrue);
    expect(analytics.active, isFalse);
    expect(analytics.installId, isEmpty);
    expect(wire.bodies, isEmpty);
  });

  test('a failed consent save stays off, removes the id and is shown',
      () async {
    final _FakeWire wire = _FakeWire();
    final _FailingWriteStorage storage = _FailingWriteStorage();
    final PostHog analytics = _postHog(wire);
    await _start(analytics, storage: storage);
    wire.bodies.clear();

    storage.failWrite = true;
    expect(await analytics.setConsent(false), isFalse);
    expect(analytics.consent, isFalse);
    expect(analytics.consentProblem, isTrue);
    expect(analytics.installId, isEmpty);
    analytics.capture('after_off');
    expect(wire.bodies, isEmpty);

    // The switch is off, and a retry that succeeds clears the notice.
    storage.failWrite = false;
    expect(await analytics.setConsent(false), isTrue);
    expect(analytics.consentProblem, isFalse);
    expect(storage.read('posthog.consent'), 'false');
    expect(storage.read('posthog.install_id'), isNull);
  });

  test('turning consent on again starts a brand new identity', () async {
    final _FakeWire wire = _FakeWire();
    final MemoryPostHogStorage storage = MemoryPostHogStorage(<String, String>{'posthog.consent': 'true'});
    int ids = 0;
    final PostHog analytics = PostHog(
      apiKey: 'phc_test',
      sender: wire.send,
      clock: () => DateTime.utc(2026, 11, 22, 12),
      newId: () => 'install-${++ids}',
    );
    await _start(analytics, storage: storage);
    expect(analytics.installId, 'install-1');
    wire.bodies.clear();

    await analytics.setConsent(false);
    expect(storage.read('posthog.install_id'), isNull);
    await analytics.setConsent(true);
    expect(analytics.installId, 'install-2');
    expect(storage.read('posthog.install_id'), 'install-2');
    expect(storage.read('posthog.consent'), 'true');
    analytics.capture('after_on');
    await pumpEventQueue();
    expect(wire.events.single['distinct_id'], 'install-2');
  });

  test('a relaunch while off mints no identity and sends nothing', () async {
    final _FakeWire wire = _FakeWire();
    final MemoryPostHogStorage storage = MemoryPostHogStorage(
      <String, String>{'posthog.consent': 'false'},
    );
    int ids = 0;
    final PostHog analytics = PostHog(
      apiKey: 'phc_test',
      sender: wire.send,
      newId: () => 'install-${++ids}',
    );
    await _start(analytics, storage: storage);
    expect(analytics.consent, isFalse);
    expect(analytics.installId, isEmpty);
    expect(ids, 0);
    expect(storage.read('posthog.install_id'), isNull);
    expect(wire.bodies, isEmpty);
  });

  test('a stored choice that is neither on nor off counts as off', () async {
    final _FakeWire wire = _FakeWire();
    final PostHog analytics = _postHog(wire);
    await _start(
      analytics,
      storage: MemoryPostHogStorage(<String, String>{'posthog.consent': 'fal'}),
    );
    await pumpEventQueue();
    expect(wire.bodies, isEmpty);
    expect(analytics.consent, isFalse);
    expect(analytics.consentProblem, isTrue);
    expect(analytics.installId, isEmpty);
  });

  test('fresh installs send nothing until explicit consent', () async {
    final wire = _FakeWire();
    final storage = MemoryPostHogStorage();
    final analytics = _postHog(wire);
    await _start(analytics, storage: storage);
    analytics.capture('before');
    await pumpEventQueue();
    expect(analytics.consent, isFalse);
    expect(analytics.consentProblem, isFalse);
    expect(storage.read('posthog.install_id'), isNull);
    expect(wire.bodies, isEmpty);
    expect(await analytics.setConsent(true), isTrue);
    analytics.capture('after');
    await pumpEventQueue();
    expect(wire.events.single['event'], 'after');
  });

  test('a failed identity save keeps analytics off and is shown', () async {
    final _FakeWire wire = _FakeWire();
    final _FailingWriteStorage storage = _FailingWriteStorage()
      ..failWrite = true;
    final PostHog analytics = _postHog(wire);
    await _start(analytics, storage: storage);
    expect(analytics.consent, isFalse);
    expect(analytics.consentProblem, isTrue);
    expect(analytics.installId, isEmpty);
    expect(wire.bodies, isEmpty);
  });


  test('off survives a relaunch after a transient write failure', () async {
    final _FailOnceStorage storage = _FailOnceStorage();
    final PostHog first = _postHog(_FakeWire());
    await _start(first, storage: storage);
    expect(await first.setConsent(false), isTrue);
    expect(first.consent, isFalse);

    final _FakeWire wire = _FakeWire();
    final PostHog second = PostHog(
      apiKey: 'phc_test',
      sender: wire.send,
      clock: () => DateTime.utc(2026, 11, 22, 12),
      newId: () => 'new-id',
    );
    await _start(second, storage: storage);
    await pumpEventQueue();
    expect(second.consent, isFalse);
    expect(second.installId, isEmpty);
    expect(wire.bodies, isEmpty);
  });

  test('a capture queued before off is rechecked and dropped', () async {
    final _FakeWire wire = _FakeWire();
    final MemoryPostHogStorage storage = MemoryPostHogStorage(<String, String>{'posthog.consent': 'true'});
    final PostHog analytics = _postHog(wire);
    await _start(analytics, storage: storage);
    await pumpEventQueue();
    wire.bodies.clear();

    analytics.capture('queued');
    await analytics.setConsent(false);
    await pumpEventQueue();
    expect(wire.bodies, isEmpty);
  });

  test('a capture during a pending off is dropped', () async {
    final _FakeWire wire = _FakeWire();
    final _SlowWriteStorage storage = _SlowWriteStorage();
    final PostHog analytics = _postHog(wire);
    await _start(analytics, storage: storage);
    wire.bodies.clear();

    storage.gate = Completer<void>();
    final Future<bool> turningOff = analytics.setConsent(false);
    // Off is already in memory while the save is still in flight.
    analytics.capture('during_off');
    expect(wire.bodies, isEmpty);
    storage.gate!.complete();
    expect(await turningOff, isTrue);
    expect(wire.bodies, isEmpty);
  });

  test('duration and hint buckets are stable', () {
    expect(postHogDurationBucket(const Duration(seconds: 12)), 'under_30s');
    expect(postHogDurationBucket(const Duration(seconds: 45)), '30_to_60s');
    expect(postHogDurationBucket(const Duration(minutes: 2)), '1_to_3m');
    expect(postHogDurationBucket(const Duration(minutes: 5)), '3_to_10m');
    expect(postHogDurationBucket(const Duration(minutes: 30)), 'over_10m');
    expect(postHogHintBucket(0), '0');
    expect(postHogHintBucket(1), '1');
    expect(postHogHintBucket(2), '2');
    expect(postHogHintBucket(9), '3_plus');
  });
}
