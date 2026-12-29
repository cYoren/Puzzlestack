library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'posthog_transport.dart';

/// The whole PostHog integration: events, the opt-out, and the off switches.
///
/// Nothing here is an SDK. One plain HTTPS POST to PostHog's batch endpoint,
/// fire and forget, small enums and numbers only. No board, no seed, no answer,
/// no nickname, no streak, no email: those are not ours to send.
///
/// Three ways to switch it off, cheapest first:
///
///  1. Reset the project API key in PostHog. Every installed build is rejected
///     at the edge; nothing to ship, no store review.
///  2. Set [postHogKey] to `''`. [active] turns false, every call returns
///     without touching the network, and the next build goes out quiet.
///  3. Delete this file and its four call sites: `main.dart` (start),
///     `ui/core/juice/game_scaffold.dart` (a board started),
///     `ui/core/assist/hint_request.dart` (a hint was taken),
///     `providers/user_providers.dart` (a solve and the first value),
///     `providers/daily_five_providers.dart`, `ui/features/plus/plus_sheet.dart`
///     and `data/purchase/plus_controller.dart`. Settings loses its switch.
///
/// The transport is the only thing split into another file, because `dart:io`
/// cannot compile for the browser; the app's web build sends nothing. The
/// website's pages have their own tiny module (`docs/js/analytics.js`).
///
/// A release build must not reach live players through an over-the-air update,
/// and this app ships with Shorebird configured (`shorebird.yaml`).
/// [kLiveStoreVersion] is the version currently in the stores; a build at or
/// below it does not send, and neither does a build that predates this file.
///
/// The release that decides is the **installed native version and build
/// number**, read from the platform at runtime, never the Dart constant below:
/// a Shorebird patch replaces this file but not the binary, so a patched
/// `1.1.0+16` build reports `1.1.0+16` and stays silent. `package_info_plus` is
/// a native plugin, which also means Shorebird itself refuses to patch a
/// release that never had it.

/// The PostHog project "Games and small sites". A project key is public by
/// design, like a Sentry DSN; it can only ingest, not read.
const String postHogKey = 'phc_zLwpAJq2pqBggPtCN2VF4EvuNR8wk2uoSpK62A6hhT6o';

/// Names this product in every event. The site's pages use `puzzlestack-web`.
const String postHogApp = 'puzzlestack';

/// The version this source tree is. Only the test that keeps it equal to
/// `pubspec.yaml` reads it: what an event reports is the *installed native*
/// version ([PostHog.nativeVersion]), so a patch cannot claim a newer build.
const String postHogBuildVersion = '1.1.1';

/// The release live on the stores when this file was written, **version and
/// build number together**, because that pair is what identifies a binary.
/// Not what this code is: it is the floor. Anything at or below it was built
/// before this file existed, so it stays silent however new its Dart code is.
///
/// On 2026-11-22 no version had been released: the App Store has `1.1.0`
/// waiting for review and Play has `1.1.0+16` on the internal track only. That
/// `1.1.0+16` binary is the one a patch could reach, so it is the floor. The
/// next release above it is the first build that reports anything.
///
/// Both halves matter: `package_info_plus` reports `version` and `buildNumber`
/// as separate fields, and a store release that only bumps the build number
/// still has to be recognised as newer. See [postHogRelease].
const String kLiveStoreVersion = '1.1.0+16';

/// How long analytics may hold up the first frame. A slow platform channel is
/// a reason to report nothing, never a reason to delay launch.
const Duration _startTimeout = Duration(seconds: 2);

/// The release a binary is, from the two fields `package_info_plus` reports.
/// Null when there is no version to speak of, which fails closed.
///
/// `'1.1.0'` with build `'17'` is `'1.1.0+17'`: a build-only bump is a
/// different, newer release and must be able to turn analytics on.
String? postHogRelease(String version, String buildNumber) {
  if (version.isEmpty) return null;
  return buildNumber.isEmpty ? version : '$version+$buildNumber';
}

final Uri postHogEndpoint = Uri.parse('https://us.i.posthog.com/batch/');

/// A batched payload as the wire sends it. Injected in tests.
typedef PostHogSender = Future<bool> Function(Uri endpoint, String body);

const String _installIdRow = 'posthog.install_id';
const String _consentRow = 'posthog.consent';
const String _consentFallbackRow = 'posthog.consent_fallback';

/// Any property whose key looks like something a person typed or owns is
/// dropped before the payload is built. It is applied to the properties a call
/// site supplies, never to this module's own envelope (`app`, `platform`,
/// `app_version`, `locale`), which every event needs. Belt and braces: no call
/// site sends a personal key in the first place.
final RegExp postHogBlockedKey = RegExp(
  r'(email|name|token|password|secret|message|text|query|prompt|content|transcript|note)',
  caseSensitive: false,
);

/// A duration as one of five buckets. Only the bucket is sent; exact
/// milliseconds stay on the device.
String postHogDurationBucket(Duration duration) {
  final int ms = duration.inMilliseconds;
  if (ms < 30000) return 'under_30s';
  if (ms < 60000) return '30_to_60s';
  if (ms < 180000) return '1_to_3m';
  if (ms < 600000) return '3_to_10m';
  return 'over_10m';
}

/// How many hints a board took, as a bucket.
String postHogHintBucket(int hints) {
  if (hints <= 0) return '0';
  if (hints == 1) return '1';
  if (hints == 2) return '2';
  return '3_plus';
}

/// Keeps only properties this module is allowed to send: enums, numbers,
/// booleans and short strings, with any personal-looking key dropped.
Map<String, Object?> postHogSafeProperties(Map<String, Object?> properties) {
  final Map<String, Object?> safe = <String, Object?>{};
  properties.forEach((String key, Object? value) {
    if (value == null) return;
    if (postHogBlockedKey.hasMatch(key)) return;
    if (value is num || value is bool || value is String) safe[key] = value;
  });
  return safe;
}

/// Where the install id and the switch survive a restart.
///
/// A read that cannot answer throws, and a write or delete answers whether the
/// row is durable. Consent treats both failures as off.
abstract class PostHogStorage {
  String? read(String key);
  Future<bool> write(String key, String value);
  Future<bool> delete(String key);
}

/// The real one: `SharedPreferences`, already a dependency.
class PostHogPrefsStorage implements PostHogStorage {
  PostHogPrefsStorage(this._prefs);

  final SharedPreferences _prefs;

  /// Null when the platform store cannot be opened. Analytics then stays off
  /// for the launch and Settings says so.
  static Future<PostHogPrefsStorage?> open() async {
    try {
      // Bounded: this runs before the first frame, and a device whose
      // preferences are slow must not delay launch.
      return PostHogPrefsStorage(
        await SharedPreferences.getInstance()
            .timeout(const Duration(seconds: 2)),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  String? read(String key) => _prefs.getString(key);

  @override
  Future<bool> write(String key, String value) async {
    try {
      return await _prefs.setString(key, value);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> delete(String key) async {
    try {
      return await _prefs.remove(key);
    } catch (_) {
      return false;
    }
  }
}

class MemoryPostHogStorage implements PostHogStorage {
  MemoryPostHogStorage([Map<String, String>? seed]) : _rows = {...?seed};

  final Map<String, String> _rows;

  @override
  String? read(String key) => _rows[key];

  @override
  Future<bool> write(String key, String value) async {
    _rows[key] = value;
    return true;
  }

  @override
  Future<bool> delete(String key) async {
    _rows.remove(key);
    return true;
  }
}

class PostHog {
  PostHog({
    String? apiKey,
    this.app = postHogApp,
    this.version = postHogBuildVersion,
    this.platform = 'unknown',
    this.locale = '',
    PostHogSender? sender,
    DateTime Function()? clock,
    String Function()? newId,
  })  : apiKey = apiKey ?? postHogKey,
        _send = sender ?? postHogPost,
        _clock = clock ?? DateTime.now,
        _newId = newId ?? _randomId;

  /// The one instance the app talks to. Tests build their own.
  static PostHog instance = PostHog();

  final String apiKey;
  final String app;
  final String version;

  /// `android`, `ios`, `linux`, `windows`, `macos`, or `web` in a site build.
  String platform;

  /// The UI language, so a funnel can be read per language without asking who
  /// the player is.
  String locale;

  final PostHogSender _send;
  final DateTime Function() _clock;
  final String Function() _newId;

  PostHogStorage? _storage;
  String _installId = '';
  bool _consent = true;
  bool _consentProblem = false;
  int _boardHints = 0;

  /// The version of the **binary** this Dart code is running inside, read from
  /// the platform. A Shorebird patch cannot change it, which is the whole
  /// point: a patched 1.1.0 still says 1.1.0.
  String? _nativeVersion;

  /// The installed binary's version, once [start] has read it. Null when the
  /// platform could not answer, which is a reason to stay silent.
  String? get nativeVersion => _nativeVersion;

  /// Does this build send at all? False with an empty key, false on the web
  /// build, false when the player turned the switch off, and false unless the
  /// installed native version is above the one live in the stores.
  bool get active {
    final String? version = _nativeVersion;
    return apiKey.isNotEmpty &&
        _consent &&
        !isPostHogWebBuild &&
        version != null &&
        version.isNotEmpty &&
        compareVersions(version, kLiveStoreVersion) > 0;
  }

  /// What the Settings switch shows. The player's choice, whether or not this
  /// build happens to have a key.
  bool get consent => _consent;

  /// True when the switch or the identity could not be read or saved, so the
  /// session stays off and Settings explains why.
  bool get consentProblem => _consentProblem;

  /// The random per-install id. Never an account, never a device id.
  String get installId => _installId;

  /// How many hints the board on screen has taken.
  int get boardHints => _boardHints;

  /// Called once from `main()` before the first frame: reads the switch, the
  /// install id and the installed native version, remembers the first two, and
  /// reports the open that just happened.
  ///
  /// [nativeVersion] exists for tests. Left null, the version is read from the
  /// platform; a version that cannot be read is a version that does not send.
  Future<void> start({
    String? platform,
    String? locale,
    PostHogStorage? storage,
    String? nativeVersion,
  }) async {
    if (platform != null && platform.isNotEmpty) this.platform = platform;
    if (locale != null && locale.isNotEmpty) this.locale = locale;
    _storage = storage ?? await _bounded(PostHogPrefsStorage.open);
    _nativeVersion = nativeVersion != null && nativeVersion.isNotEmpty
        ? nativeVersion
        : (nativeVersion == null ? await _readNativeVersion() : null);
    _consentProblem = false;
    _installId = '';

    final PostHogStorage? rows = _storage;
    if (rows == null) {
      // A storage that cannot open cannot remember "off", so fail closed and
      // let Settings show that the choice is unavailable on this launch.
      _consent = false;
      _consentProblem = true;
      capture('app_opened');
      return;
    }

    String? storedConsent;
    String? fallbackConsent;
    try {
      storedConsent = rows.read(_consentRow);
      fallbackConsent = rows.read(_consentFallbackRow);
    } catch (_) {
      _consent = false;
      _consentProblem = true;
      capture('app_opened');
      return;
    }
    // Today's default stays: a missing row means on for new and existing
    // players. An explicit "false" in either row is off, including a fallback
    // saved when the first write failed.
    _consent =
        storedConsent != 'false' && fallbackConsent != 'false';

    if (!_consent) {
      // Off: keep the identity removed, never mint one while off.
      final bool removed = await _boundedDelete(rows, _installIdRow);
      if (!removed) _consentProblem = true;
      capture('app_opened');
      return;
    }

    String? storedId;
    try {
      storedId = rows.read(_installIdRow);
    } catch (_) {
      _consent = false;
      _consentProblem = true;
      capture('app_opened');
      return;
    }
    if (storedId != null && storedId.isNotEmpty) {
      _installId = storedId;
    } else {
      final String fresh = _newId();
      final bool saved = await _boundedWrite(rows, _installIdRow, fresh);
      if (!saved) {
        _consent = false;
        _consentProblem = true;
      } else {
        _installId = fresh;
      }
    }

    capture('app_opened');
  }

  /// The installed app's own release, so a patch cannot claim to be newer than
  /// the release it landed in. Version and build number both come from the
  /// binary, and both are compared (see [kLiveStoreVersion]).
  Future<String?> _readNativeVersion() async {
    try {
      final PackageInfo info =
          await PackageInfo.fromPlatform().timeout(_startTimeout);
      return postHogRelease(info.version, info.buildNumber);
    } catch (_) {
      return null;
    }
  }

  /// Runs a startup step with a ceiling. A timeout is the same as the platform
  /// never answering: the caller's fail-closed path takes over.
  static Future<T?> _bounded<T>(Future<T?> Function() work) async {
    try {
      return await work().timeout(_startTimeout);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _boundedWrite(
    PostHogStorage rows,
    String key,
    String value,
  ) async {
    try {
      return await rows.write(key, value).timeout(_startTimeout);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _boundedDelete(PostHogStorage rows, String key) async {
    try {
      return await rows.delete(key).timeout(_startTimeout);
    } catch (_) {
      return false;
    }
  }

  /// The Settings switch.
  ///
  /// Turning off stops everything at once, saves "false" first and then removes
  /// the install id. Turning on again saves a brand new id and only then turns
  /// events on. Any failed read or save stays off and answers false so Settings
  /// can say so.
  Future<bool> setConsent(bool enabled) async {
    if (_consent == enabled && !_consentProblem) return true;
    final PostHogStorage? rows = _storage;
    if (rows == null) {
      _consent = false;
      _consentProblem = true;
      return false;
    }
    if (!enabled) {
      _consent = false;
      bool saved = await _boundedWrite(rows, _consentRow, 'false');
      if (!saved) {
        // A transient write failure gets one retry, then a fallback row so
        // the next launch still reads off instead of resurrecting consent.
        saved = await _boundedWrite(rows, _consentRow, 'false');
      }
      if (saved) {
        await _boundedDelete(rows, _consentFallbackRow);
      } else {
        saved = await _boundedWrite(rows, _consentFallbackRow, 'false');
      }
      final bool removed = await _boundedDelete(rows, _installIdRow);
      _installId = '';
      _consentProblem = !saved || !removed;
      return !_consentProblem;
    }

    // Off to on: start a new identity, then save consent on.
    final String fresh = _newId();
    final bool idSaved = await _boundedWrite(rows, _installIdRow, fresh);
    if (!idSaved) {
      _consent = false;
      _consentProblem = true;
      return false;
    }
    final bool consentSaved = await _boundedWrite(rows, _consentRow, 'true');
    if (!consentSaved) {
      _consent = false;
      _consentProblem = true;
      _installId = '';
      await _boundedDelete(rows, _installIdRow);
      return false;
    }
    bool fallbackCleared = await _boundedDelete(rows, _consentFallbackRow);
    if (!fallbackCleared) {
      fallbackCleared = await _boundedWrite(rows, _consentFallbackRow, 'true');
    }
    if (!fallbackCleared) {
      _consent = false;
      _consentProblem = true;
      _installId = '';
      return false;
    }
    _installId = fresh;
    _consent = true;
    _consentProblem = false;
    return true;
  }

  /// Resets the statistics identity for a full data reset. An explicit off
  /// stays off with no identity; when analytics is on, the rows are removed
  /// and a fresh identity is saved under the same on choice.
  Future<bool> resetIdentity() async {
    final PostHogStorage? rows = _storage;
    if (rows == null) {
      _consent = false;
      _consentProblem = true;
      _installId = '';
      return false;
    }
    if (!_consent) {
      bool saved = await _boundedWrite(rows, _consentRow, 'false');
      if (!saved) {
        saved = await _boundedWrite(rows, _consentFallbackRow, 'false');
      }
      final bool idDeleted = await _boundedDelete(rows, _installIdRow);
      _installId = '';
      _consent = false;
      _consentProblem = !saved || !idDeleted;
      return !_consentProblem;
    }

    final bool consentDeleted = await _boundedDelete(rows, _consentRow);
    final bool fallbackDeleted =
        await _boundedDelete(rows, _consentFallbackRow);
    final bool idDeleted = await _boundedDelete(rows, _installIdRow);
    if (!consentDeleted || !fallbackDeleted || !idDeleted) {
      await _boundedWrite(rows, _consentRow, 'true');
      _consent = false;
      _consentProblem = true;
      _installId = '';
      return false;
    }
    final String fresh = _newId();
    final bool idSaved = await _boundedWrite(rows, _installIdRow, fresh);
    final bool consentSaved =
        idSaved && await _boundedWrite(rows, _consentRow, 'true');
    if (!idSaved || !consentSaved) {
      await _boundedWrite(rows, _consentRow, 'true');
      _consent = false;
      _consentProblem = true;
      _installId = '';
      await _boundedDelete(rows, _installIdRow);
      return false;
    }
    _installId = fresh;
    _consent = true;
    _consentProblem = false;
    return true;
  }

  /// A board became visible. Resets the hint count for it.
  void boardStarted({required String gameId, String? difficulty}) {
    _boardHints = 0;
    capture('puzzle_started', <String, Object?>{
      'game_id': gameId,
      if (difficulty != null && difficulty.isNotEmpty) 'difficulty': difficulty,
    });
  }

  /// One hint was taken on the board on screen.
  void boardHinted() {
    if (_boardHints < 99) _boardHints += 1;
  }

  /// A board was finished, solved or given up on. [firstValue] is the first
  /// puzzle the player ever finished.
  void boardFinished({
    required String gameId,
    String? difficulty,
    Duration? elapsed,
    bool assisted = false,
    bool firstValue = false,
  }) {
    capture('puzzle_completed', <String, Object?>{
      'game_id': gameId,
      if (difficulty != null && difficulty.isNotEmpty) 'difficulty': difficulty,
      'duration_bucket':
          elapsed == null ? 'unknown' : postHogDurationBucket(elapsed),
      'hints': postHogHintBucket(_boardHints),
      'assisted': assisted,
    });
    if (firstValue) {
      capture('first_value', <String, Object?>{'game_id': gameId});
    }
    _boardHints = 0;
  }

  /// One event. Never throws, never waits, never retries.
  void capture(String event, [Map<String, Object?> properties = const {}]) {
    if (!active) return;
    final Map<String, Object?> payload = <String, Object?>{
      'app': app,
      'platform': platform,
      if (locale.isNotEmpty) 'locale': locale,
      'app_version': _nativeVersion,
      r'$process_person_profile': false,
      ...postHogSafeProperties(properties),
    };
    final Map<String, Object?> entry = <String, Object?>{
      'event': event,
      'distinct_id': _installId.isEmpty ? 'unstarted' : _installId,
      'timestamp': _clock().toUtc().toIso8601String(),
      'properties': payload,
    };
    scheduleMicrotask(() {
      unawaited(_post(<Map<String, Object?>>[entry]));
    });
  }

  Future<void> _post(List<Map<String, Object?>> batch) async {
    // Rechecked at post time: an event captured just before off is dropped.
    if (batch.isEmpty || apiKey.isEmpty || !active) return;
    final String body = jsonEncode(<String, Object?>{
      'api_key': apiKey,
      'batch': batch,
    });
    try {
      await _send(postHogEndpoint, body).timeout(const Duration(seconds: 5));
    } catch (_) {
      // Analytics is never a player-visible failure.
    }
  }

  /// Compares dotted versions numerically: "1.1.10" is above "1.1.9", which a
  /// string comparison gets backwards. Build numbers after `+` are compared
  /// too, so two builds of the same version are ordered.
  static int compareVersions(String a, String b) {
    final List<int> left = _numbers(a);
    final List<int> right = _numbers(b);
    final int length = left.length > right.length ? left.length : right.length;
    for (int i = 0; i < length; i++) {
      final int l = i < left.length ? left[i] : 0;
      final int r = i < right.length ? right[i] : 0;
      if (l != r) return l < r ? -1 : 1;
    }
    return 0;
  }

  static List<int> _numbers(String version) => version
      .split(RegExp(r'[^0-9]+'))
      .where((String part) => part.isNotEmpty)
      .map((String part) => int.tryParse(part) ?? 0)
      .toList();

  static String _randomId() {
    final Random random = Random.secure();
    final List<int> bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final String hex =
        bytes.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

/// The app's instance, so a call site reads `postHog.capture(...)`.
PostHog get postHog => PostHog.instance;

/// The Settings switch, as state so the row repaints.
class AnalyticsConsent extends Notifier<bool> {
  @override
  bool build() => postHog.consent;

  /// The Settings switch flips this before `setAnalyticsConsent` has written it
  /// to storage, so the row repaints at once. `state` is protected in Riverpod
  /// 3, so the caller goes through this instead of setting it.
  void set(bool enabled) => state = enabled;
}

final NotifierProvider<AnalyticsConsent, bool> analyticsConsentProvider =
    NotifierProvider<AnalyticsConsent, bool>(AnalyticsConsent.new);

/// Whether the last read or save of the switch failed. Settings shows this so
/// a failed switch is never silently treated as on.
class AnalyticsConsentProblem extends Notifier<bool> {
  @override
  bool build() => postHog.consentProblem;

  void set(bool value) => state = value;
}

final NotifierProvider<AnalyticsConsentProblem, bool>
    analyticsConsentProblemProvider =
    NotifierProvider<AnalyticsConsentProblem, bool>(
      AnalyticsConsentProblem.new,
    );

/// What the Settings row calls. Answers whether the choice is durable.
Future<bool> setAnalyticsConsent(bool enabled) async {
  return postHog.setConsent(enabled);
}
