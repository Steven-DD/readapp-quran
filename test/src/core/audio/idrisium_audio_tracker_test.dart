import "dart:io";

import "package:al_furkan/src/core/audio/cubit/ayah_key_cubit.dart";
import "package:al_furkan/src/core/audio/cubit/player_position_cubit.dart";
import "package:al_furkan/src/core/audio/cubit/player_state_cubit.dart";
import "package:al_furkan/src/core/audio/cubit/segmented_quran_reciter_cubit.dart";
import "package:al_furkan/src/core/audio/services/idrisium_audio_tracker.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce/hive.dart";
import "package:just_audio/just_audio.dart" hide PlayerState;

class _FakeReciterCubit extends SegmentedQuranReciterCubit {
  final Map<String, List<List>> fakeSegments;

  _FakeReciterCubit(this.fakeSegments);

  @override
  List<List>? getAyahSegments(String ayahKey) => fakeSegments[ayahKey];
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp("tracker_test_");
    Hive.init(tempDir.path);
    await Hive.openBox("user");
  });

  tearDownAll(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    "ignores stale tail position right after ayah switch to prevent premature page jump",
    () async {
      DateTime fakeNow = DateTime(2026, 12, 30, 8, 30, 0);
      final posCubit = PlayerPositionCubit();
      final stateCubit = PlayerStateCubit(
        PlayerState(isPlaying: true, state: ProcessingState.ready),
      );
      final ayahCubit = AyahKeyCubit();
      final highlightCubit = AudioAyahHighlightCubit();
      final reciterCubit = _FakeReciterCubit({
        "2:255": [
          [1, 0, 1000],
          [2, 5000, 9500],
        ],
        "2:256": [
          [1, 0, 1000],
          [2, 2000, 4000],
          [3, 8000, 10000],
        ],
      });

      final tracker = IdrisiumAudioTracker(
        positionCubit: posCubit,
        stateCubit: stateCubit,
        ayahCubit: ayahCubit,
        reciterCubit: reciterCubit,
        highlightCubit: highlightCubit,
        nowProvider: () => fakeNow,
      );

      addTearDown(() async {
        tracker.dispose();
        await posCubit.close();
        await stateCubit.close();
        await ayahCubit.close();
        await reciterCubit.close();
        await highlightCubit.close();
      });

      // Play 2:255 from start, then advance to tail at 9500ms
      ayahCubit.changeCurrentAyahKey("2:255");
      await Future<void>.delayed(Duration.zero);
      posCubit.changeCurrentPosition(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      posCubit.changeCurrentPosition(const Duration(milliseconds: 9500));
      await Future<void>.delayed(Duration.zero);
      expect(highlightCubit.state.activeAyahKey, "2:255");
      expect(highlightCubit.state.activeWordKey, "2:255:2");

      // Switch to 2:256 while a stale 9600ms tick arrives 100ms later
      ayahCubit.changeCurrentAyahKey("2:256");
      await Future<void>.delayed(Duration.zero);
      expect(highlightCubit.state.activeAyahKey, "2:256");
      expect(highlightCubit.state.activeWordKey, isNull);

      fakeNow = fakeNow.add(const Duration(milliseconds: 100));
      posCubit.changeCurrentPosition(const Duration(milliseconds: 9600));
      await Future<void>.delayed(Duration.zero);
      // MUST NOT jump prematurely to word 3 ("2:256:3")!
      expect(highlightCubit.state.activeWordKey, isNull);

      // Once position resets near zero (150ms), exact word tracking resumes
      fakeNow = fakeNow.add(const Duration(milliseconds: 80));
      posCubit.changeCurrentPosition(const Duration(milliseconds: 150));
      await Future<void>.delayed(Duration.zero);
      expect(highlightCubit.state.activeAyahKey, "2:256");
      expect(highlightCubit.state.activeWordKey, "2:256:1");

      // Advancing to 8200ms now highlights word 3 normally
      fakeNow = fakeNow.add(const Duration(milliseconds: 500));
      posCubit.changeCurrentPosition(const Duration(milliseconds: 8200));
      await Future<void>.delayed(Duration.zero);
      expect(highlightCubit.state.activeWordKey, "2:256:3");
    },
  );
}
