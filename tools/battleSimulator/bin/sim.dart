import 'dart:convert';
import 'dart:io';
import 'package:lore_battle_simulator/simulator.dart';

Json read(File f) => jsonDecode(f.readAsStringSync()) as Json;

String git(List<String> args) {
  final r = Process.runSync('git', args);
  if (r.exitCode != 0) throw StateError(r.stderr);
  return r.stdout.toString().trim();
}

void main(List<String> args) {
  try {
    if (args.length != 3 && args.length != 5 ||
        args.first != (args.length == 3 ? 'batch' : 'replay')) {
      throw FormatException(
        'batch CONFIG OUTPUT | replay CONFIG ID SEED OUTPUT',
      );
    }
    final file = File(args[1]);
    final source = read(file);
    final archived = source.containsKey('revision') && source['scene'] is Json;
    final config = archived ? source['config'] as Json : source;
    final scene = archived
        ? source['scene'] as Json
        : read(File.fromUri(file.absolute.uri.resolve(config['scene'])));
    final cases = experiments(scene, config);
    final report = <String, dynamic>{
      'revision': git(['rev-parse', 'HEAD']),
      if (archived) 'sourceRevision': source['revision'],
      'dirty': git(['status', '--porcelain']).isNotEmpty,
      'dart': Platform.version,
      'config': config,
      'scene': scene,
      'policy': cases.values.first.policy.toJson(),
    };
    final lines = StringBuffer();
    if (args.first == 'replay') {
      final sim = cases[args[2]];
      if (sim == null) throw FormatException('편성 ID 목록 ${cases.keys}');
      final r = sim.run(int.parse(args[3]), trace: true);
      report.addAll({'id': args[2], 'replay': r});
      lines.writeln(
        '${args[2]} seed=${r["seed"]} ${r["status"]} rounds=${r["rounds"]}',
      );
      if ([
        'exception',
        'unsupported',
        'stepLimit',
        'roundLimit',
      ].contains(r['status']))
        exitCode = 1;
    } else {
      lines.writeln(
        '시드 ${config["first"]}부터 편성당 ${config["count"]}회 · ${cases.values.first.policy.mode.name} · ${cases.values.first.policy.force ? "강제 자동 실험" : "자동 선택 조건 적용"}\n',
      );
      final rows = <String, Json>{};
      report['rows'] = rows;
      lines.writeln('| 편성 | 등급 | 개전 | 승리/표본 | 부상 중단 | 항복 중단 | 패배 | 기타 |');
      lines.writeln('|---|---|---|---:|---:|---:|---:|---|');
      for (final entry in cases.entries) {
        final row = entry.value.batch(config['first'], config['count']);
        rows[entry.key] = row;
        final c = Map<String, int>.from(row['counts']);
        int take(String key) => c.remove(key) ?? 0;
        lines.writeln(
          '| ${entry.key} | ${row["start"]["grade"]} | ${row["start"]["opening"]} | ${take("win")}/${row["samples"]} | ${take("injury")} | ${take("surrender")} | ${take("lose")} | ${c.isEmpty ? "-" : c} |',
        );
        if (c.keys.any(
          const {
            'exception',
            'unsupported',
            'stepLimit',
            'roundLimit',
          }.contains,
        ))
          exitCode = 1;
      }
    }
    final out = File(args.last)..parent.createSync(recursive: true);
    out.writeAsStringSync(
      '${const JsonEncoder.withIndent("  ").convert(report)}\n',
    );
    if (args.first == 'batch')
      File('${out.path}.md').writeAsStringSync(lines.toString());
    stdout.write(lines);
  } catch (e) {
    stderr.writeln(e);
    exitCode = 2;
  }
}
