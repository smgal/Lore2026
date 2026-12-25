import 'package:flutter/painting.dart';
import 'package:lore_world/lore_world.dart' show LoreWorld;
import 'package:lore_world_text/lore_world_text.dart'
    show companionNames, memberDisplayName, memberName;

import '../../application/language_settings.dart';
import '../../domain/console/console_log.dart';
import '../../utils/hd_text_utils.dart';

final _speaker = RegExp(r'^@B[^@\n]+@@: ');
final _directionMarks = RegExp(r'[\u200e\u200f\u202c-\u202e]');
final _visible = RegExp(r'[^\s\u200e\u200f\u202c-\u202e]');
final _wordCharacter = RegExp(r'[\p{L}\p{N}\p{Co}_]', unicode: true);
final _koreanEnding = RegExp(
  r'(?:님)?(?:(?:이|은|는|가|을|를|의|도|만|과|와|랑|에|께|에게|한테|에서|께서|'
  r'으로|로|부터|까지|처럼|보다|마다|라고|이라고|라는|이라는|란|이란|이오|이다|'
  r'입니다|이라네|이네|일세|이었\p{L}*|였\p{L}*|인|들))*'
  r'(?![\p{L}\p{N}_])',
  unicode: true,
);

// Some resource names are labels for unnamed speakers, species, or rooms.
const _genericLabels = {
  '다른 차원에서 온 자',
  '악의 전사',
  '로어 특공대 대장',
  '천부의 재능',
  '생존자',
  '드라코니안',
  '은둔자',
  '해골',
  '광산 감독',
  '신전의 현자',
  '인간 포로',
  '기계 생명체',
  '투옥된 기사',
  '피라미드의 남자',
  '카노푸스의 어머니',
  '로어 헌터의 아내',
  '베스퍼 생존자',
  '가이아 테라 성주',
  '라스트디치 성주',
  '배리언트 피플즈 성주',
  '워터 필드 국왕',
  '피라미드',
  '오두막',
};

const _castlesWithShortNames = {
  'map.E1_LastDitch.title',
  'map.E1_Valiant.title',
  'map.E2_LastDitch.title',
  'map.E3_LastDtch.title',
  'map.E3_Valiant.title',
};

List<List<HDDialogueNameRange>> dialogueNameRanges(
  String raw,
  List<TextSpan> lines,
  LoreWorld world,
) {
  final result = [for (final _ in lines) <HDDialogueNameRange>[]];
  final settings = HDLanguageSettings();
  final language = settings.selected;
  final names = <String, HDDialogueNameKind>{};

  String displayName(String value) =>
      settings.displayText(value).replaceAll(_directionMarks, '').trim();

  void add(String value, HDDialogueNameKind kind) {
    final name = displayName(value);
    if (name.isNotEmpty) names[name] = kind;
  }

  for (final entry in settings.dialogueNameSources) {
    if (_genericLabels.contains(entry.value)) continue;
    final place = entry.key.startsWith('map.');
    final kind = place ? HDDialogueNameKind.place : HDDialogueNameKind.person;
    final value = settings.source(entry.key, entry.value);
    add(value, kind);
    if (_castlesWithShortNames.contains(entry.key)) {
      if (language.usesKoreanResources) {
        add(value.substring(0, value.length - 1), kind);
      } else if (value.startsWith('Castle ')) {
        add(value.substring('Castle '.length), kind);
      }
    }
  }
  add(
    settings.source('place.dryland_gate', '그라운드 게이트'),
    HDDialogueNameKind.place,
  );
  add(
    settings.source('place.lava_gate', '라바 게이트'),
    HDDialogueNameKind.place,
  );
  add(
    settings.source(
      'packages.lore_battle_text.lib.src.names.e936861f5763a60f',
      '메이저 미라',
    ),
    HDDialogueNameKind.person,
  );
  for (final name
      in companionNames[world.episode]?.values ?? const <String>[]) {
    if (!_genericLabels.contains(name)) add(name, HDDialogueNameKind.person);
  }
  for (final member in world.presentMembers) {
    final name = memberName(member, episode: world.episode);
    if (!_genericLabels.contains(name)) {
      add(
        memberDisplayName(
          member,
          episode: world.episode,
          preserveIdentity: true,
        ),
        HDDialogueNameKind.person,
      );
    }
  }
  if (names.isEmpty) return result;

  String plainText(String text) => HDTextUtils.parseRichText(
    text,
  ).toPlainText().replaceAll(_directionMarks, '');

  final text = plainText(raw);
  final prefix = _speaker.stringMatch(raw);
  final bodyStart = prefix == null
      ? 0
      : plainText(prefix).length.clamp(0, text.length);
  final english = language == HDLanguage.english;
  final byLowercase = english
      ? {
          for (final entry in names.entries)
            entry.key.toLowerCase(): entry.value,
        }
      : const <String, HDDialogueNameKind>{};
  final spellings = names.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  final pattern = RegExp(
    spellings.map(RegExp.escape).join('|'),
    caseSensitive: !english,
  );
  final glyphs = _visible.allMatches(text).map((match) => match.start).toList();
  final ranges = <HDDialogueNameRange>[];
  var cursor = 0;
  for (final match in pattern.allMatches(text, bodyStart)) {
    if (language.cjkFont == null &&
        match.start > bodyStart &&
        _wordCharacter.hasMatch(text[match.start - 1])) {
      continue;
    }
    if (language == HDLanguage.korean &&
        _koreanEnding.matchAsPrefix(text, match.end) == null) {
      continue;
    }
    if (english &&
        match.end < text.length &&
        _wordCharacter.hasMatch(text[match.end])) {
      continue;
    }
    final name = match[0]!;
    final lower = name.toLowerCase();
    final kind =
        names[name] ?? (english && name != lower ? byLowercase[lower] : null);
    if (kind == null) continue;
    while (cursor < glyphs.length && glyphs[cursor] < match.start) {
      cursor++;
    }
    final start = cursor;
    while (cursor < glyphs.length && glyphs[cursor] < match.end) {
      cursor++;
    }
    if (start < cursor) {
      ranges.add((start: start, end: cursor, kind: kind));
    }
  }

  // Wrapping can drop a leading space or add bidi controls. Match in the
  // logical message first, then map the same visible characters to each line.
  var lineStart = 0;
  for (var i = 0; i < lines.length && ranges.isNotEmpty; i++) {
    final offsets = _visible.allMatches(lines[i].toPlainText()).toList();
    final lineEnd = lineStart + offsets.length;
    for (final range in ranges) {
      final start = range.start.clamp(lineStart, lineEnd);
      final end = range.end.clamp(lineStart, lineEnd);
      if (start < end) {
        result[i].add((
          start: offsets[start - lineStart].start,
          end: offsets[end - lineStart - 1].end,
          kind: range.kind,
        ));
      }
    }
    lineStart = lineEnd;
  }
  return result;
}
