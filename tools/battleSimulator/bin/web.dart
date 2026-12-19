import 'dart:convert';
import 'dart:io';

import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'sheet.dart' show read;

Future<void> main(List<String> args) async {
  final sheet = Sheet(read('sheets/v1.json'));
  final base = read('sheets/baseline.json.gz');
  final power = read('sheets/power-v1.json.gz');
  check(
    power['sheet'] == sheet.hash &&
        power['baseline'] == digest(base['results']),
    '전투력 기준 불일치',
  );
  final evaluations = {for (final r in power['rows']) r['id']: r};
  final current = args.isEmpty ? base : read(args.single);
  check(
    base['hash'] == sheet.hash && current['hash'] == sheet.hash,
    '다른 시트 결과입니다',
  );
  final changed = args.isEmpty
      ? <String, dynamic>{}
      : compareReports(base, current)['changed'] as Json;
  final results = current['results'];
  final index = gzip.encode(
    utf8.encode(
      jsonEncode({
        'hash': sheet.hash,
        'seeds': sheet.seeds,
        'policies': sheet.data['policies'],
        'compared': args.isNotEmpty,
        'revision': current['revision'],
        'dirty': current['dirty'],
        'rows': [
          for (final row in sheet.rows.values)
            {
              ...row,
              for (final mode in modes)
                mode: results[row['id']][mode]['counts'],
              'changed': changed.containsKey(row['id']),
              'grade': results[row['id']]['start']['grade'],
            },
        ],
      }),
    ),
  );
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 5187);
  print('http://127.0.0.1:${server.port}');
  await for (final req in server) {
    final res = req.response;
    try {
      res.headers.set('Cache-Control', 'no-store');
      if (req.headers.host != '127.0.0.1' ||
          req.headers.value('sec-fetch-site') == 'cross-site') {
        res.statusCode = 403;
        continue;
      }
      final path = req.uri.path;
      if (req.method == 'GET' &&
          const ['/', '/app.js', '/style.css'].contains(path)) {
        res.headers.contentType = path == '/'
            ? ContentType.html
            : ContentType(
                'text',
                path.endsWith('css') ? 'css' : 'javascript',
                charset: 'utf-8',
              );
        res.add(
          File(path == '/' ? 'web/index.html' : 'web$path').readAsBytesSync(),
        );
        continue;
      }
      res.headers.contentType = ContentType.json;
      if (path == '/index') {
        res.headers.set('Content-Encoding', 'gzip');
        res.add(index);
      } else if (path == '/case') {
        final id = req.uri.queryParameters['id']!;
        final row = sheet.rows[id]!;
        res.write(
          jsonEncode({
            'setup': sheet.input(row).toJson(),
            'evaluation': evaluations[id],
            'current': results[id],
            'baseline': base['results'][id],
            'delta': changed[id],
          }),
        );
      } else if (path == '/simulate' &&
          req.method == 'POST' &&
          req.headers.contentType?.mimeType == 'application/json') {
        check(req.contentLength > 0 && req.contentLength <= 100000, '입력 크기 초과');
        final j = jsonDecode(await utf8.decoder.bind(req).join());
        final sim = Simulator(
          BattleSetup.fromJson(j['setup']),
          Policy(j['policy']),
        );
        check(
          sim.policy.maxSteps <= 20000 && sim.policy.maxRounds <= 500,
          '웹 상한 초과',
        );
        final seed = j['seed'] as int;
        if (j['trace'] == true) {
          final r = sim.run(seed, trace: true, measure: true);
          final recorded = j['expected'];
          if (recorded != null)
            r['matches'] =
                digest(sim.run(seed, measure: true)).substring(0, 16) ==
                recorded;
          res.write(jsonEncode(r));
        } else {
          final count = j['count'] as int;
          check(count >= 1 && count <= 20, '묶음당 1~20회');
          res.write(
            jsonEncode(summarize(sim, List.generate(count, (i) => seed + i))),
          );
        }
      } else {
        res.statusCode = 404;
      }
    } catch (e) {
      res.statusCode = 400;
      res.write(jsonEncode({'error': e.toString()}));
    } finally {
      await res.close();
    }
  }
}
