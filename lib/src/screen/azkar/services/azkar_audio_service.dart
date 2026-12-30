import "dart:async";
import "dart:io";

import "package:al_furkan/src/core/audio/services/hf_audio_mirror.dart";
import "package:dio/dio.dart";
import "package:flutter/foundation.dart";
import "package:just_audio/just_audio.dart";
import "package:just_audio_background/just_audio_background.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";

enum AzkarAudioStatus { idle, loading, playing, paused, error }

@immutable
class AzkarAudioSnapshot {
  final AzkarAudioStatus status;
  final String? activeAudioPath;
  final String? errorMessage;

  const AzkarAudioSnapshot({
    this.status = AzkarAudioStatus.idle,
    this.activeAudioPath,
    this.errorMessage,
  });

  static const AzkarAudioSnapshot idle = AzkarAudioSnapshot();
}

/// Downloads, caches, and plays per-item Hisn al-Muslim Azkar Arabic audio
/// hosted on Hugging Face (`DingAI/readapp-quran-assets`) with China-first
/// mirroring (`hf-mirror.com` → `huggingface.co`).
///
/// The underlying [AudioPlayer] is created lazily on first playback so widget
/// tests that never tap Play do not touch native platform audio plugins.
class AzkarAudioService {
  static const String mirrorHost = HfAudioMirror.mirrorHost;
  static const String originHost = HfAudioMirror.originHost;
  static const String officialDatasetRepo = HfAudioMirror.officialDatasetRepo;
  static const int _minValidBytes = 1024;

  final ValueNotifier<AzkarAudioSnapshot> state =
      ValueNotifier<AzkarAudioSnapshot>(AzkarAudioSnapshot.idle);

  final Dio _dio;
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _playerStateSub;
  CancelToken? _downloadCancelToken;
  String? _loadedAudioPath;
  bool _disposed = false;

  AzkarAudioService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 30),
              ),
            );

  /// Ordered candidate URLs (`hf-mirror.com` first, then `huggingface.co`).
  static List<String> candidateUrls(String audioRelPath) {
    final clean = audioRelPath.trim().replaceFirst(RegExp(r"^/+"), "");
    if (clean.isEmpty) return const <String>[];
    return <String>[
      "$mirrorHost/datasets/$officialDatasetRepo/resolve/main/$clean",
      "$originHost/datasets/$officialDatasetRepo/resolve/main/$clean",
    ];
  }

  /// Sanitized local cache filename derived from a relative dataset path.
  static String cacheFileName(String audioRelPath) {
    final normalized = audioRelPath.trim().replaceAll("\\", "/");
    final base = p.posix.basename(normalized);
    return base.replaceAll(RegExp(r"[^A-Za-z0-9._-]"), "_");
  }

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;

    final player = AudioPlayer();
    _player = player;
    _playerStateSub = player.playerStateStream.listen((playerState) {
      if (_disposed) return;
      final active = state.value.activeAudioPath;
      if (active == null) return;

      if (playerState.processingState == ProcessingState.completed) {
        unawaited(_handleTrackCompleted(player));
        return;
      }

      if (state.value.status == AzkarAudioStatus.loading) return;

      if (playerState.playing) {
        _emit(
          AzkarAudioSnapshot(
            status: AzkarAudioStatus.playing,
            activeAudioPath: active,
          ),
        );
      } else if (playerState.processingState == ProcessingState.ready) {
        _emit(
          AzkarAudioSnapshot(
            status: AzkarAudioStatus.paused,
            activeAudioPath: active,
          ),
        );
      }
    });
    return player;
  }

  Future<void> _handleTrackCompleted(AudioPlayer player) async {
    try {
      await player.pause();
      await player.seek(Duration.zero);
    } catch (_) {
      // Ignore cleanup errors on completed track.
    }
    if (!_disposed) {
      _emit(AzkarAudioSnapshot.idle);
    }
  }

  void _emit(AzkarAudioSnapshot next) {
    if (_disposed) return;
    state.value = next;
  }

  Future<Directory> _cacheDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, "azkar_audio"));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Ensures [audioRelPath] is downloaded and cached locally, returning the
  /// validated MP3 file.
  Future<File> ensureCached(
    String audioRelPath, {
    CancelToken? cancelToken,
  }) async {
    final urls = candidateUrls(audioRelPath);
    if (urls.isEmpty) {
      throw ArgumentError.value(audioRelPath, "audioRelPath", "must not be empty");
    }

    final dir = await _cacheDirectory();
    final fileName = cacheFileName(audioRelPath);
    final target = File(p.join(dir.path, fileName));
    if (target.existsSync() && target.lengthSync() > _minValidBytes) {
      return target;
    }

    final part = File("${target.path}.part");
    Object? lastError;

    for (final url in urls) {
      if (cancelToken?.isCancelled == true) {
        throw DioException.requestCancelled(
          requestOptions: RequestOptions(path: url),
          reason: "Cancelled",
        );
      }
      try {
        if (part.existsSync()) {
          await part.delete();
        }
        await _dio.download(
          url,
          part.path,
          cancelToken: cancelToken,
          deleteOnError: true,
        );
        if (!part.existsSync() || part.lengthSync() <= _minValidBytes) {
          throw const FileSystemException("Downloaded audio file is too small");
        }
        if (target.existsSync()) {
          await target.delete();
        }
        await part.rename(target.path);
        return target;
      } on DioException catch (e) {
        lastError = e;
        if (part.existsSync()) {
          try {
            await part.delete();
          } catch (_) {}
        }
        if (e.type == DioExceptionType.cancel) rethrow;
      } catch (e) {
        lastError = e;
        if (part.existsSync()) {
          try {
            await part.delete();
          } catch (_) {}
        }
      }
    }

    throw lastError ?? StateError("Failed to download audio: $audioRelPath");
  }

  /// Plays [audioRelPath] if idle/different, pauses if currently playing, or
  /// resumes if paused.
  Future<void> playOrToggle(String audioRelPath, {String? title}) async {
    final clean = audioRelPath.trim();
    if (clean.isEmpty || _disposed) return;

    final current = state.value;
    if (current.activeAudioPath == clean) {
      if (current.status == AzkarAudioStatus.loading) return;
      final player = _ensurePlayer();
      if (current.status == AzkarAudioStatus.playing) {
        await player.pause();
        _emit(
          AzkarAudioSnapshot(
            status: AzkarAudioStatus.paused,
            activeAudioPath: clean,
          ),
        );
        return;
      }
      if (current.status == AzkarAudioStatus.paused &&
          _loadedAudioPath == clean) {
        _emit(
          AzkarAudioSnapshot(
            status: AzkarAudioStatus.playing,
            activeAudioPath: clean,
          ),
        );
        unawaited(player.play());
        return;
      }
    }

    _downloadCancelToken?.cancel("Switched track");
    final cancelToken = CancelToken();
    _downloadCancelToken = cancelToken;

    _emit(
      AzkarAudioSnapshot(
        status: AzkarAudioStatus.loading,
        activeAudioPath: clean,
      ),
    );

    try {
      final player = _ensurePlayer();
      await player.stop();

      final file = await ensureCached(clean, cancelToken: cancelToken);
      if (_disposed || cancelToken.isCancelled) return;

      final AudioSource source = (Platform.isLinux || Platform.isWindows)
          ? AudioSource.file(file.path)
          : AudioSource.file(
              file.path,
              tag: MediaItem(
                id: clean,
                album: "حصن المسلم",
                title: (title != null && title.trim().isNotEmpty)
                    ? title.trim()
                    : "أذكار المسلم",
              ),
            );
      await player.setAudioSource(source);
      _loadedAudioPath = clean;
      if (_disposed || cancelToken.isCancelled) return;

      _emit(
        AzkarAudioSnapshot(
          status: AzkarAudioStatus.playing,
          activeAudioPath: clean,
        ),
      );
      unawaited(player.play());
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || _disposed) return;
      debugPrint("[AzkarAudio] download error for $clean: $e");
      _emit(
        AzkarAudioSnapshot(
          status: AzkarAudioStatus.error,
          activeAudioPath: clean,
          errorMessage: e.message ?? e.toString(),
        ),
      );
      rethrow;
    } catch (e, st) {
      if (_disposed) return;
      debugPrint("[AzkarAudio] playback error for $clean: $e\n$st");
      _emit(
        AzkarAudioSnapshot(
          status: AzkarAudioStatus.error,
          activeAudioPath: clean,
          errorMessage: e.toString(),
        ),
      );
      rethrow;
    } finally {
      if (identical(_downloadCancelToken, cancelToken)) {
        _downloadCancelToken = null;
      }
    }
  }

  Future<void> stop() async {
    _downloadCancelToken?.cancel("Stopped");
    _downloadCancelToken = null;
    _loadedAudioPath = null;
    final player = _player;
    if (player != null) {
      try {
        await player.stop();
      } catch (_) {}
    }
    _emit(AzkarAudioSnapshot.idle);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _downloadCancelToken?.cancel("Disposed");
    _downloadCancelToken = null;
    await _playerStateSub?.cancel();
    _playerStateSub = null;
    final player = _player;
    _player = null;
    if (player != null) {
      await player.dispose();
    }
    state.dispose();
  }
}
