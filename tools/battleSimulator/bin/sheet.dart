import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';

Json read(String path) {
  final bytes = File(path).readAsBytesSync();
  return jsonDecode(
    utf8.decode(path.endsWith('.gz') ? gzip.decode(bytes) : bytes),
  );
}

void save(String path, Json data) {
  final file = File(path);
  if (file.existsSync()) throw StateError('기존 파일 보호 $path');
  final bytes = utf8.encode(jsonEncode(data));
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(path.endsWith('.gz') ? gzip.encode(bytes) : bytes);
}

String git(List<String> args) {
  final r = Process.runSync('git', args);
  if (r.exitCode != 0) throw StateError(r.stderr);
  return r.stdout.toString().trim();
}

Future<Json> run(
  Sheet sheet, {
  Json Function(Sheet, Json) inspect = evaluate,
}) async {
  final tasks = sheet.rows.values.toList();
  final results = <String, dynamic>{};
  final watch = Stopwatch()..start();
  final report = {
    'hash': sheet.hash,
    'seeds': sheet.seeds,
    'revision': git(['rev-parse', 'HEAD']),
    'dirty': git(['status', '--porcelain']).isNotEmpty,
    'dart': Platform.version,
    'results': results,
  };
  for (var i = 0; i < tasks.length; i += 400) {
    final chunk = tasks.skip(i).take(400).toList();
    final parts = await Future.wait([
      for (var j = 0; j < 4; j++)
        Isolate.run(() {
          return {
            for (var k = j; k < chunk.length; k += 4)
              chunk[k]['id'] as String: inspect(sheet, chunk[k]),
          };
        }),
    ]);
    for (var k = 0; k < chunk.length; k++) {
      final id = chunk[k]['id'];
      results[id] = parts[k % 4][id]!;
    }
    print('${results.length}/${tasks.length} · ${watch.elapsed.inSeconds}s');
  }
  check(results.length == sheet.rows.length, '결과 누락');
  return report;
}

Future<void> main(List<String> args) async {
  switch (args) {
    case ['verify', final output]:
      final sheet = Sheet(read('sheets/v1.json'));
      final baseline = read('sheets/baseline.json.gz');
      check(sheet.hash == baseline['hash'], '기준 시트가 변경되었습니다');
      if (File(output).existsSync() || File('$output.diff.json').existsSync()) {
        throw StateError('새 출력 경로를 선택하세요');
      }
      final report = await run(sheet);
      final delta = compareReports(baseline, report);
      save(output, report);
      save('$output.diff.json', delta);
      print('기준 대비 변경 ${delta["changed"].length}/${delta["rows"]}');
      if (delta['changed'].isNotEmpty) exitCode = 1;
    case ['run', final input, final output]:
      if (File(output).existsSync()) throw StateError('새 출력 경로를 선택하세요');
      final sheet = Sheet(read(input));
      final report = await run(sheet);
      save(output, report);
      for (final mode in modes) {
        final counts = <String, int>{};
        for (final row in (report['results'] as Json).values) {
          (row[mode]['counts'] as Json).forEach(
            (k, v) => counts[k] = (counts[k] ?? 0) + (v as int),
          );
        }
        print('$mode $counts');
        if (counts.keys.any(issues.contains)) exitCode = 1;
      }
    case ['diff', final baseline, final current, final output]:
      final delta = compareReports(read(baseline), read(current));
      save(output, delta);
      print('변경 ${delta["changed"].length}/${delta["rows"]}');
    case [
      'replay',
      final input,
      final id,
      final mode,
      final seed,
      final output,
    ]:
      final sheet = Sheet(read(input));
      final sim = Simulator(sheet.input(sheet.rows[id]!), sheet.policy(mode));
      save(output, sim.run(int.parse(seed), trace: true, measure: true));
    default:
      stderr.writeln(
        'verify OUTPUT | run SHEET OUTPUT | diff OLD NEW OUTPUT | replay SHEET ID MODE SEED OUTPUT',
      );
      exitCode = 2;
  }
}
