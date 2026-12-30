import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myune_music/lyrics/lyrics_handler.dart';
import 'package:myune_music/lyrics/parser/parsed_models.dart';
import 'package:myune_music/lyrics/parser/lyric_converter.dart';
import 'package:myune_music/page/playlist/playlist_models.dart';
import 'package:myune_music/page/setting/settings_provider.dart';
import 'package:myune_music/services/notification_service.dart';
import 'package:myune_music/window/desktop_lyrics.dart';
import 'package:myune_music/src/rust/frb_generated.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('original stays intact, skip pronunciation and duplicates', () {
    LyricLine line(List<String> words) =>
        LyricLine(timestamp: Duration.zero, texts: words);
    expect(desktopLine(line(['風', 'kaze', '风'])), (
      original: '風',
      translation: '风',
    ));
    expect(desktopLine(line(['夜', '夜'])).translation, isEmpty);
    expect(desktopLine(line(['空', 'sora'])).translation, isEmpty);
    expect(desktopLine(line(['星', 'ほし'])).translation, isEmpty);
    expect(desktopLine(line([])).original, isEmpty);
  });
  test('desktop translation is independent of the main window locale', () {
    const data = ParsedLyrics(
      lines: [
        ParsedLine(
          startMs: 0,
          endMs: 1000,
          words: [ParsedWord(startMs: 0, endMs: 1000, text: '空')],
          translations: [
            ParsedSubLine(language: 'en', text: 'sky'),
            ParsedSubLine(language: 'zh-Hans', text: '天空'),
          ],
        ),
      ],
    );
    final line = LyricConverter.convert(data, preferredLanguages: ['en']).first;
    expect(line.texts.last, 'sky');
    expect(desktopLine(line).translation, '天空');
  });
  Future<LyricsHandler> handler() async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.initializationFuture;
    final h = LyricsHandler(
      settingsProvider: settings,
      notificationService: NotificationService(),
      notifyListeners: () {},
      getCurrentSong: () => null,
    );
    addTearDown(() {
      h.dispose();
      settings.dispose();
    });
    return h;
  }

  test('external LRC, seeks, gaps, and replacing a track', () async {
    final dir = await Directory.systemTemp.createTemp('myune-lyrics');
    addTearDown(() => dir.delete(recursive: true));
    await File(p.join(dir.path, 'first.lrc')).writeAsString(
      '[00:10.00]空\n[00:10.00]天空\n[00:12.00]\n[00:24.00]花びら\n[00:24.00]花瓣',
    );
    await File(p.join(dir.path, 'next.lrc')).writeAsString('[00:00.00]one');
    final h = await handler();
    await h.loadLyricsForSong(p.join(dir.path, 'first.mp3'));
    DesktopLine at(int sec) {
      h.updateLyricLine(Duration(seconds: sec));
      return desktopLine(h.currentLyrics[h.currentLyricLineIndex]);
    }

    expect(at(1).original, isEmpty);
    expect(at(11).translation, '天空');
    expect(at(15).original, isEmpty);
    expect(at(29).translation, '花瓣');
    expect(at(11).translation, '天空');
    await h.loadLyricsForSong(p.join(dir.path, 'next.mp3'));
    expect(at(0), (original: 'one', translation: ''));
    h.clearLyrics();
    expect(h.currentLyricLineIndex, -1);
  });
  // Optional local Windows fixture, no LRC alongside the MP3.
  final fixture = Platform.environment['MYUNE_TEST_TRACK'];
  if (fixture != null) {
    test(
      'read 32 timed pairs from MP3 with the Rust metadata reader',
      () async {
        await RustLib.init();
        addTearDown(RustLib.dispose);
        final h = await handler();
        await h.loadLyricsForSong(fixture);
        final real = h.currentLyrics
            .where((line) => !line.isInterlude)
            .toList();
        expect(real.length, 32);
        for (final line in real) {
          expect(desktopLine(line).translation, isNotEmpty);
          h.updateLyricLine(line.timestamp);
          expect(h.currentLyrics[h.currentLyricLineIndex], line);
        }
      },
    );
  }
}
