// Run from the repository root with the package configuration of lore_world_text.
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:crypto/crypto.dart';

import '../packages/cm2_script/lib/cm2_script.dart' as cm2;

final _hangul = RegExp(r'[가-힣ㄱ-ㅣ]');
final _catalog = <String, String>{};
final _bySource = <String, String>{};
final _previousIds = <String, String>{};
final _unregistered = <String>[];
final _quoted = RegExp(r'"([^"\r\n]*)"');
const _displayCommands = {
  'Talk',
  'Say',
  'NPC::Say',
  'NPC::ArrivalSay',
  'Arrival::Talk',
  'Arrival::Say',
  'Result',
  'Notice',
  'Log',
  'Answer',
  'SetHeader',
  'Ask',
  'Select::Add',
  'Title::Line',
  'Letter::Add',
  'Letter::AddPicture',
  'Battle::SetRepeatText',
  'Battle::SetRenewText',
};

String _digest(String value) =>
    sha1.convert(utf8.encode(value)).toString().substring(0, 16);

final _slots = RegExp(r'\{arg\d+(?::[^{}]+)?\}|' + cm2.cm2TemplateSlot.pattern);
final _argumentSlot = RegExp(
  r'^\{(arg\d+)(?::(?:possessive|object|count:[^{}:]+:[^{}:]+))?\}$',
);
final _colorTags = RegExp(r'@[0-9A-Ga-g@]');
final _icons = RegExp(r'[\u2600-\u27bf\u{1f000}-\u{1faff}]', unicode: true);
final _translationArtifact = RegExp(r'<unk>|⁇|\uFFFD|9320\d{3}79');

String _tokens(RegExp pattern, String value, {bool ordered = false}) {
  final tokens = pattern.allMatches(value).map((m) {
    final token = m[0]!;
    final argument = _argumentSlot.firstMatch(token);
    return argument == null ? token : '{${argument[1]}}';
  }).toList();
  if (!ordered) tokens.sort();
  return tokens.join('\u0000');
}

void _add(String id, String value, {bool sourceLookup = true}) {
  final old = _catalog[id];
  if (old != null && old != value)
    throw StateError('Duplicate message ID: $id');
  _catalog[id] = value;
  if (sourceLookup) _bySource.putIfAbsent(value, () => id);
}

void _source(String group, String value) {
  if (value.isEmpty || _bySource.containsKey(value)) return;
  _add(_previousIds[value] ?? '$group.${_digest(value)}', value);
}

String _path(File file) => file.path.replaceAll('\\', '/');

Iterable<File> _files(String directory, String suffix) =>
    Directory(directory)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith(suffix))
        .toList()
      ..sort((a, b) => _path(a).compareTo(_path(b)));

/// Collect display templates and other Korean literals used by CM2 commands.
Iterable<String> extractCm2Messages(String content) =>
    _cm2Messages(cm2.parseScript(content.replaceAll('\r\n', '\n')));

Iterable<String> _cm2Messages(Iterable<cm2.ScriptStatement> statements) sync* {
  for (final statement in statements) {
    if (statement is cm2.IfStatement) {
      yield* _cm2Messages(statement.body);
      yield* _cm2Messages(statement.elseBody);
      continue;
    }
    if (statement is! cm2.CommandStatement) continue;
    for (var index = 0; index < statement.args.length; index++) {
      final display =
          _displayCommands.contains(statement.command) &&
          (statement.command != 'Letter::AddPicture' || index == 1);
      if (display) {
        final joined = cm2.joinStringTemplate(statement.args[index]);
        if (joined != null) {
          yield joined.template;
          continue;
        }
      }
      for (final match in _quoted.allMatches(statement.args[index])) {
        final value = match[1]!;
        if (display || _hangul.hasMatch(value)) yield value;
      }
    }
  }
}

class _Strings extends RecursiveAstVisitor<void> {
  _Strings(this.group);
  final String group;

  void _string(StringLiteral node) {
    if (node.parent is AdjacentStrings) return;
    final value = node.stringValue;
    if (value != null) {
      if (_hangul.hasMatch(value)) _source(group, value);
      return;
    }
    final template = StringBuffer();
    var argumentCount = 0;
    void collect(StringLiteral literal) {
      switch (literal) {
        case AdjacentStrings(:final strings):
          for (final part in strings) {
            collect(part);
          }
        case SimpleStringLiteral(:final value):
          template.write(value);
        case StringInterpolation(:final elements):
          for (final element in elements) {
            switch (element) {
              case InterpolationString(:final value):
                template.write(value);
              case InterpolationExpression():
                template.write('{arg${argumentCount++}}');
            }
          }
      }
    }

    collect(node);
    final korean = template.toString();
    if (!_hangul.hasMatch(korean) || _constantOrDiagnostic(node)) return;
    final id = '$group.message.${_digest(korean)}';
    _add(id, korean);
    _unregistered.add('$group:${node.offset}: $korean');
  }

  bool _constantOrDiagnostic(AstNode node) {
    for (var parent = node.parent; parent != null; parent = parent.parent) {
      if (parent is VariableDeclarationList && parent.isConst ||
          parent is InstanceCreationExpression &&
              parent.keyword?.lexeme == 'const' ||
          parent is ListLiteral && parent.constKeyword != null ||
          parent is SetOrMapLiteral && parent.constKeyword != null ||
          parent is ThrowExpression ||
          parent is MethodInvocation &&
              {'debugPrint', 'print'}.contains(parent.methodName.name))
        return true;
      if (parent is Statement) break;
    }
    return false;
  }

  @override
  void visitAdjacentStrings(AdjacentStrings node) => _string(node);
  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) => _string(node);
  @override
  void visitStringInterpolation(StringInterpolation node) => _string(node);

  @override
  void visitNamedArgument(NamedArgument node) {
    // Member.name is player data, including a developer scene's default name.
    final call = node.parent?.parent;
    if (node.name.lexeme == 'name' &&
        (call is InstanceCreationExpression &&
                call.constructorName.type.toSource() == 'Member' ||
            call is MethodInvocation && call.methodName.name == 'Member')) {
      return;
    }
    super.visitNamedArgument(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    // The set contains grammatical alternatives, not display resources.
    if (group.endsWith('.josa') && node.name.lexeme == '_afterConsonant') {
      return;
    }
    if (group == 'lore2026_app.lib.presentation.host.dialogue_names' &&
        {'_koreanEnding', '_genericLabels'}.contains(node.name.lexeme)) {
      // These literals classify existing text and are never displayed.
      return;
    }
    if (group.endsWith('.title_flow')) {
      const ids = {
        'trilogyTitle': 'title.trilogy',
        'newGameLabel': 'title.newGame',
        'continueLabel': 'title.continue',
        'creditsLabel': 'title.credits',
        'devMenuLabel': 'title.developer',
        'cellarLabel': 'title.cellar',
      };
      final id = ids[node.name.lexeme];
      final value = node.initializer;
      if (id != null && value is StringLiteral && value.stringValue != null) {
        _add(id, value.stringValue!);
      }
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (group.endsWith('.noun') && node.name.lexeme == '_pickWith') return;
    super.visitMethodDeclaration(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final arguments = node.argumentList.arguments;
    final method = node.methodName.name;
    // Skip only grammatical arguments. The noun/name argument may itself
    // contain display text, including a single Korean syllable.
    final particleIndex = switch (method) {
      'josa' || 'particle' || 'koreanParticle' || 'nameWith' => 1,
      '_whoWith' when group.endsWith('.sentences') => 2,
      'who'
          when group.endsWith('.sentences') &&
              node.thisOrAncestorOfType<FunctionDeclaration>()?.name.lexeme ==
                  'refusalLine' =>
        0,
      'w' when group.endsWith('.sentences') => 1,
      '_pick' when group.endsWith('.noun') => 1,
      _ => null,
    };
    if (particleIndex != null) {
      node.target?.accept(this);
      for (final argument in arguments.take(particleIndex)) {
        argument.accept(this);
      }
      return;
    }
    final explicitMessage =
        node.target?.toSource() == 'LoreMessages' &&
        node.methodName.name == 'text';
    if ((explicitMessage || node.methodName.name == 'source') &&
        arguments.length >= 2) {
      final id = arguments[0];
      final value = arguments[1];
      if (id is StringLiteral &&
          value is StringLiteral &&
          id.stringValue != null &&
          value.stringValue != null) {
        _add(id.stringValue!, value.stringValue!);
        for (final argument in arguments.skip(2)) {
          argument.accept(this);
        }
        return;
      }
    }
    super.visitMethodInvocation(node);
  }
}

/// The same validation used by the command-line catalog check.
String? translationError(String? korean, String value) {
  if (korean == null || (korean.trim().isNotEmpty && value.trim().isEmpty)) {
    return 'invalid message';
  }
  if (_tokens(_slots, value) != _tokens(_slots, korean) ||
      _raceTokens(value) != _raceTokens(korean) ||
      _tokens(_colorTags, value, ordered: true) !=
          _tokens(_colorTags, korean, ordered: true) ||
      _tokens(_icons, value) != _tokens(_icons, korean) ||
      '\n'.allMatches(value).length != '\n'.allMatches(korean).length ||
      '\t'.allMatches(value).length != '\t'.allMatches(korean).length) {
    return 'changed arguments or display tags';
  }
  final visible = value
      .replaceAllMapped(cm2.cm2LanguageTag, (match) => match[3]!)
      .replaceAll(_slots, '');
  if (_hangul.hasMatch(visible)) return 'untranslated Korean';
  if (_translationArtifact.hasMatch(value) &&
      !_translationArtifact.hasMatch(korean)) {
    return 'translation artifact';
  }
  return null;
}

String _raceTokens(String value) {
  final tags =
      cm2.cm2LanguageTag
          .allMatches(value)
          .map(
            (match) => '${match[1]}:${match[2]}:${_tokens(_slots, match[3]!)}',
          )
          .toList()
        ..sort();
  return tags.join('\u0000');
}

void main(List<String> args) {
  const assets = 'lore2026_app/assets';
  final output = File('$assets/common/language_ko.json');
  final check = args.contains('--check');
  final existing = output.existsSync()
      ? Map<String, String>.from(jsonDecode(output.readAsStringSync()) as Map)
      : <String, String>{};
  for (final entry in existing.entries) {
    if (!entry.key.contains('.message.') &&
        !entry.key.startsWith('npc.') &&
        !entry.key.startsWith('map.') &&
        !entry.key.startsWith('dev.') &&
        !entry.key.startsWith('title.') &&
        !entry.key.startsWith('ending.')) {
      _previousIds.putIfAbsent(entry.value, () => entry.key);
    }
  }

  final mapImport = args
      .where((arg) => arg.startsWith('--map-titles='))
      .firstOrNull;
  // 맵 자체는 읽지 않는다. OpenAPI로 얻은 맵 ID별 표시 이름을 유지한다.
  if (mapImport == null) {
    for (final entry in existing.entries.where(
      (e) => e.key.startsWith('map.') && e.key.endsWith('.title'),
    )) {
      _add(entry.key, entry.value);
    }
  } else {
    for (final item
        in jsonDecode(File(mapImport.substring(13)).readAsStringSync())
            as List) {
      final id = 'map.${item['name']}.title';
      _add(id, item['title'] as String);
    }
  }

  for (var episode = 1; episode <= 3; episode++) {
    final root = '$assets/ep$episode';
    for (final file in _files(root, '.cm2')) {
      final path = _path(file)
          .substring(assets.length + 1)
          .replaceAll('/', '.')
          .replaceAll('.cm2', '');
      for (final message in extractCm2Messages(file.readAsStringSync())) {
        _source('cm2.$path', message);
      }
    }
    for (final file in _files('$root/npcs', 'profile.json')) {
      final profile = jsonDecode(file.readAsStringSync()) as Map;
      for (final field in ['name', 'unknownName', 'epithet', 'fullName']) {
        final value = profile[field];
        if (value == null || (value is String && value.trim().isEmpty)) {
          if (field == 'epithet' || field == 'fullName') continue;
        }
        _add(
          'npc.ep$episode.${profile['id']}.$field',
          value as String,
          sourceLookup: field == 'name' || field == 'unknownName',
        );
      }
    }
    final dev =
        jsonDecode(File('$assets/dev/ep$episode.json').readAsStringSync())
            as Map;
    for (final scene in dev['steps'] as List) {
      for (final field in ['chapter', 'title', 'check']) {
        if (scene[field] case final String value)
          _add('dev.${scene['id']}.$field', value);
      }
    }
  }

  for (final root in [
    'lore2026_app/lib',
    'packages/lore_world_text/lib',
    'packages/lore_battle_text/lib',
  ]) {
    for (final file in _files(root, '.dart')) {
      final path = _path(file);
      if (path.endsWith('/message_resources.dart') ||
          path.contains('/scripting/') &&
              (path.endsWith('_text.dart') ||
                  path.endsWith('/text_template.dart') ||
                  path.endsWith('/hangul_script.dart')))
        continue;
      final source = file.readAsStringSync().replaceAll('\r\n', '\n');
      if (check &&
          path.startsWith('lore2026_app/lib/presentation/') &&
          !path.endsWith('/language_text.dart') &&
          RegExp(r'(?<![\w.])Text\(').hasMatch(source)) {
        _unregistered.add(
          '$path: plain Flutter Text outside the display adapter',
        );
      }
      final group = path.replaceAll('/', '.').replaceAll('.dart', '');
      final visitor = _Strings(group);
      parseString(
        content: source,
        path: path,
        throwIfDiagnostics: false,
      ).unit.accept(visitor);
    }
  }

  final ids = _catalog.keys.toList()..sort();
  final json =
      '${const JsonEncoder.withIndent('  ').convert({for (final id in ids) id: _catalog[id]})}\n';
  if (check) {
    if (_unregistered.isNotEmpty) {
      stderr.writeln('Dynamic Korean messages without a message ID:');
      for (final message in _unregistered) {
        stderr.writeln(message);
      }
      exitCode = 1;
    }
    if (!output.existsSync() ||
        output.readAsStringSync().replaceAll('\r\n', '\n') != json) {
      stderr.writeln(
        'Korean resource catalog is stale. Run the catalog generator.',
      );
      exitCode = 1;
      return;
    }
    final terms =
        jsonDecode(File('tools/lore_translation_terms.json').readAsStringSync())
            as Map;
    for (final language in ['en', 'ja', 'zh-Hans', 'zh-Hant']) {
      final file = File('$assets/common/language_$language.json');
      if (!file.existsSync()) {
        stderr.writeln('${file.path}: missing translation catalog');
        exitCode = 1;
        continue;
      }
      final translated = Map<String, String>.from(
        jsonDecode(file.readAsStringSync()) as Map,
      );
      for (final id in ids.where((id) => !translated.containsKey(id))) {
        stderr.writeln('${file.path}: missing $id');
        exitCode = 1;
      }
      for (final entry in translated.entries) {
        final korean = _catalog[entry.key];
        final error = translationError(korean, entry.value);
        if (error != null) {
          stderr.writeln('${file.path}: $error ${entry.key}');
          exitCode = 1;
          continue;
        }
        final value = entry.value;
        final expected =
            (terms[entry.key] as Map?)?[language] ??
            (terms[korean] as Map?)?[language];
        if (expected != null && expected != value) {
          stderr.writeln('${file.path}: glossary mismatch ${entry.key}');
          exitCode = 1;
        }
      }
      stdout.writeln(
        '${file.path}: ${translated.keys.where(_catalog.containsKey).length}/${ids.length} messages',
      );
    }
  } else {
    output.writeAsStringSync(json);
  }
  stdout.writeln('${ids.length} Korean resource IDs');
}
