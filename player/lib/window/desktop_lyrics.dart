import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../page/playlist/playlist_content_notifier.dart';
import '../page/playlist/playlist_models.dart';
import '../services/notification_service.dart';

typedef DesktopLine = ({String original, String translation});

final _han = RegExp(r'[\u3400-\u9fff\uf900-\ufaff]');
final _otherCjk = RegExp(r'[\u3040-\u30ff\uac00-\ud7af]');

/// LRC has no language tags. Skip pronunciation guides and duplicate vocals.
/// The native window converts only the lower row to Simplified Chinese.
DesktopLine desktopLine(LyricLine line) {
  if (line.isInterlude || line.texts.isEmpty) {
    return (original: '', translation: '');
  }
  final original = line.texts.first.trim();
  final candidates = line.desktopTranslation == null
      ? line.texts.skip(1)
      : [line.desktopTranslation!];
  for (final raw in candidates) {
    final text = raw.trim();
    if (text != original && _han.hasMatch(text) && !_otherCjk.hasMatch(text)) {
      return (original: original, translation: text);
    }
  }
  return (original: original, translation: '');
}

/// A local, one-way pipe carries only the current two lines, never audio or paths.
class DesktopLyrics extends ChangeNotifier {
  DesktopLyrics(this._player, this._notifications) {
    _player.addListener(_refresh);
    _index = _player.lyricLineIndexStream.listen((_) => _refresh());
    unawaited(_restore());
  }

  static const _key = 'windowsDesktopLyricsEnabled';
  final PlaylistContentNotifier _player;
  final NotificationService _notifications;
  late final StreamSubscription<int> _index;
  Process? _window;
  bool _enabled = false;
  bool _locked = false;
  bool _disposed = false;
  int _request = 0;
  String? _last;
  bool get enabled => _enabled;
  bool get locked => _locked;

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!_disposed && _request == 0 && (prefs.getBool(_key) ?? true)) {
      await setEnabled(true, save: false);
    }
  }

  Future<void> _save(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (_enabled == value) await prefs.setBool(_key, value);
  }

  void toggle() => unawaited(setEnabled(!_enabled));

  void toggleLock() {
    if (!_enabled) return;
    _locked = !_locked;
    _refresh();
    notifyListeners();
  }

  Future<void> setEnabled(bool value, {bool save = true}) async {
    if (_disposed || value == _enabled) return;
    final request = ++_request;
    _enabled = value;
    _locked = false;
    _last = null;
    notifyListeners();
    if (save) unawaited(_save(value));
    if (!value) {
      final old = _window;
      _window = null;
      if (old != null) await _close(old);
      return;
    }
    try {
      final exe = p.join(
        p.dirname(Platform.resolvedExecutable),
        'MyuneLyrics.exe',
      );
      final proc = await Process.start(exe, [pid.toString()]);
      unawaited(proc.stdout.drain<void>());
      unawaited(proc.stderr.drain<void>());
      unawaited(proc.stdin.done.catchError((Object _) {}));
      if (_disposed || _request != request) {
        await _close(proc);
        return;
      }
      _window = proc;
      _refresh();
      final exitCode = await proc.exitCode;
      if (_disposed || request != _request) return;
      _window = null;
      if (exitCode != 0) _notifications.error('桌面歌词窗口已意外退出');
      await setEnabled(false);
    } on ProcessException {
      if (_disposed || request != _request) return;
      _notifications.error('无法打开桌面歌词，请检查播放器目录中的 MyuneLyrics.exe');
      await setEnabled(false);
    }
  }

  Future<void> _close(Process process) async {
    try {
      await process.stdin.close();
    } on IOException {
      // The user may already have closed the overlay.
    }
  }

  void _refresh() {
    final window = _window;
    if (window == null || _disposed) return;
    final song = _player.currentSong;
    final lines = _player.currentLyrics;
    final i = _player.currentLyricLineIndex;
    final line = i >= 0 && i < lines.length ? desktopLine(lines[i]) : null;
    final active = line != null && line.original.isNotEmpty;
    final message = jsonEncode([
      active ? line.original : (song?.title ?? 'Myune Music'),
      active
          ? line.translation
          : song == null
          ? '播放歌曲后显示桌面歌词'
          : lines.isEmpty
          ? '暂无歌词'
          : song.artist,
      _locked,
    ]);
    if (_last == message) return;
    _last = message;
    try {
      window.stdin.add(utf8.encode('$message\n'));
    } on StateError {
      // exitCode will clear the switch if the window was closed by the user.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _player.removeListener(_refresh);
    unawaited(_index.cancel());
    final window = _window;
    if (window != null) unawaited(_close(window));
    super.dispose();
  }
}
