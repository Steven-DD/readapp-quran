import 'package:al_furkan/src/screen/mushaf/widgets/mushaf_layout_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qcf_quran/qcf_quran.dart';

void main() {
  group('QcfPageVirtualLayout.subPageFor', () {
    const layout = QcfPageVirtualLayout(
      slices: [
        QcfPageSlice(top: 0, bottom: 300),
        QcfPageSlice(top: 300, bottom: 600),
        QcfPageSlice(top: 600, bottom: 900),
      ],
      wordSubPages: {
        '2:7': [0, 0, 0, 1, 1, 2],
        '2:8': [2],
      },
    );

    test('maps word indices spanning multiple virtual sub-pages', () {
      expect(layout.subPageFor(2, 7), 0);
      expect(layout.subPageFor(2, 7, wordIndex: 0), 0);
      expect(layout.subPageFor(2, 7, wordIndex: 2), 0);
      expect(layout.subPageFor(2, 7, wordIndex: 3), 1);
      expect(layout.subPageFor(2, 7, wordIndex: 5), 2);
    });

    test('clamps out-of-range word indices and unknown verses safely', () {
      expect(layout.subPageFor(2, 7, wordIndex: -3), 0);
      expect(layout.subPageFor(2, 7, wordIndex: 99), 2);
      expect(layout.subPageFor(2, 8), 2);
      expect(layout.subPageFor(2, 99), 0);
    });

    test('always returns 0 when page fits on a single slice', () {
      const single = QcfPageVirtualLayout(
        slices: [QcfPageSlice(top: 0, bottom: 500)],
        wordSubPages: {
          '1:1': [0, 0, 0, 0],
        },
      );
      expect(single.subPageFor(1, 1, wordIndex: 3), 0);
    });
  });

  group('DoublePageMushafState spread mapping', () {
    test('maps boundary pages to spreads and back', () {
      expect(DoublePageMushafState.pageToSpread(1), 0);
      expect(DoublePageMushafState.spreadToPages(0), (1, null));

      expect(DoublePageMushafState.pageToSpread(2), 1);
      expect(DoublePageMushafState.pageToSpread(3), 1);
      expect(DoublePageMushafState.spreadToPages(1), (2, 3));

      expect(DoublePageMushafState.pageToSpread(604), 302);
      expect(DoublePageMushafState.spreadToPages(302), (604, null));
    });
  });

  group('wordKey prefix and 1-based to 0-based index parsing', () {
    int? parseWordIndexForAyah(String ayahKey, String? wordKey) {
      if (wordKey == null || !wordKey.startsWith('$ayahKey:')) return null;
      final wordNum = int.tryParse(wordKey.split(':').last);
      if (wordNum == null || wordNum < 1) return null;
      return wordNum - 1;
    }

    test('does not match prefix-colliding verses like 1:10 for 1:1', () {
      expect(parseWordIndexForAyah('1:1', '1:10:1'), isNull);
      expect(parseWordIndexForAyah('1:1', '1:1:1'), 0);
      expect(parseWordIndexForAyah('1:1', '1:1:4'), 3);
      expect(parseWordIndexForAyah('1:1', '1:1:0'), isNull);
    });
  });

  group('mapSpokenWordsToQcfGlyphIndices', () {
    test('skips inline waqf marks on 2:7 (12 spoken words, 14 QCF glyphs)', () {
      final content = getVerse(2, 7, verseEndSymbol: false);
      expect(
        mapSpokenWordsToQcfGlyphIndices(content, 14),
        [0, 1, 2, 3, 4, 5, 7, 8, 9, 11, 12, 13],
      );
    });

    test('skips leading Rub-el-Hizb marker and inline waqf marks on 2:26', () {
      final content = getVerse(2, 26, verseEndSymbol: false);
      final map = mapSpokenWordsToQcfGlyphIndices(content, 44);
      expect(map.length, 39);
      expect(map.first, 1);
      expect(map.last, 43);
    });

    test('falls back proportionally when glyph cursor mismatches totalGlyphs', () {
      final map = mapSpokenWordsToQcfGlyphIndices('أَ بَ تَ ثَ', 7);
      expect(map.length, 4);
      expect(map.first, 0);
      expect(map.last, 6);
    });
  });
}
