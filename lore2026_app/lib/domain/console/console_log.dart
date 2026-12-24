import 'dart:collection';

import 'localized_message.dart';

typedef HDCharacterDetails = ({
  String name,
  String role,
  Map<String, int> abilities,
  Map<String, int> skills,
});

enum HDDialogueNameKind { person, place }

typedef HDDialogueNameRange = ({int start, int end, HDDialogueNameKind kind});

/// A wrapped line retains the complete logical message and its original
/// line range so a language switch can rewrap the visible portion.
class HDConsoleLine {
  const HDConsoleLine(
    this.raw, {
    this.message,
    this.language = '',
    this.index = 0,
    this.count = 1,
    this.highlightNames = false,
    this.names = const [],
  });

  final String raw;
  final HDLocalizedMessage? message;
  final String language;
  final int index;
  final int count;
  final bool highlightNames;
  final List<HDDialogueNameRange> names;
}

class HDConsoleLog {
  final eventLines = <HDConsoleLine>[];
  final progressLines = <HDConsoleLine>[];

  late final List<String> events = _RawLines(eventLines);
  late final List<String> progress = _RawLines(progressLines);

  HDCharacterDetails? characterDetails;

  void clearEvents() {
    eventLines.clear();
    characterDetails = null;
  }

  void clearProgress() => progressLines.clear();

  void appendEvent(HDConsoleLine line) => eventLines.add(line);

  void appendProgress(HDConsoleLine line, {required int maxLinesPerPage}) {
    if (progressLines.length >= maxLinesPerPage) progressLines.removeAt(0);
    progressLines.add(line);
  }
}

/// Preserve the existing live, read-only text view for callers that hold it.
class _RawLines extends ListBase<String> {
  _RawLines(this.lines);
  final List<HDConsoleLine> lines;

  @override
  int get length => lines.length;
  @override
  set length(int value) => throw UnsupportedError('Read-only console lines');
  @override
  String operator [](int index) => lines[index].raw;
  @override
  void operator []=(int index, String value) =>
      throw UnsupportedError('Read-only console lines');
}
