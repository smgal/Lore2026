import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/scripting/text_template.dart';
import 'package:lore2026_app/domain/console/console_log.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/panels/console_panel.dart';
import 'package:lore2026_app/presentation/panels/dialogue_text.dart';
import 'package:lore2026_app/utils/hd_text_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final settings = HDLanguageSettings();
  final host = HDFlutterUiHost();

  setUpAll(() async {
    await (FontLoader(
      'DungGeunMo',
    )..addFont(rootBundle.load('assets/fonts/DungGeunMo.ttf'))).load();
    await settings.loadResources();
    SharedPreferences.setMockInitialValues({});
    await settings.init();
  });

  tearDown(() async {
    host.resetForTest();
    await settings.select(HDLanguage.korean);
  });

  List<(String, HDDialogueNameKind)> namesOnScreen() => [
    for (final line in host.displayDialogue)
      for (final name in line.names)
        (
          HDTextUtils.parseRichText(
            line.raw,
            converted: true,
          ).toPlainText().substring(name.start, name.end),
          name.kind,
        ),
  ];

  testWidgets('실제 로드안 대사의 인명과 지명에 B안 색과 점선을 그린다', (tester) async {
    final message = settings.capture(
      () => formatSpeech(
        settings.source('npc.ep1.lord_ahn.name', '로드안'),
        settings.source(
          'cm2.ep1.npcs.lord_ahn.dialog.e3f77c51d112a01c',
          '네크로만서의 영향력은 이미 로어 대륙까지 도달해 있소.',
        ),
      ),
    );
    await tester.runAsync(
      () => host.addLog(settings.resolve(message), localizedMessage: message),
    );

    expect(namesOnScreen(), [
      ('네크로만서', HDDialogueNameKind.person),
      ('로어 대륙', HDDialogueNameKind.place),
      ('메너스', HDDialogueNameKind.place),
    ]);

    final capture = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(key: capture, child: const HDDialogPanel()),
          ),
        ),
      ),
    );
    final firstLine = find.byType(HDDialogueText).first;
    final text = find.descendant(of: firstLine, matching: find.byType(Text));
    final span = tester.widget<Text>(text).textSpan! as TextSpan;
    final byText = {
      for (final child in span.children!.cast<TextSpan>())
        child.text: child.style?.color,
    };
    expect(byText['로드안'], const Color(0xFF00FFFF));
    expect(byText['네크로만서'], const Color(0xFFC5AE9C));
    expect(byText['로어 대륙'], const Color(0xFFA8B8CD));
    expect(
      byText.entries.any(
        (run) => run.key!.startsWith('의') && run.value == Colors.grey,
      ),
      isTrue,
    );
    expect(
      byText.entries.any(
        (run) => run.key!.startsWith('까지') && run.value == Colors.grey,
      ),
      isTrue,
    );

    await tester.runAsync(() async {
      final boundary =
          capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      try {
        const directory = String.fromEnvironment('LORE_SCREENSHOTS');
        if (directory.isNotEmpty) {
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          File(
            '$directory/lore-dialogue-in-game.png',
          ).writeAsBytesSync(png.buffer.asUint8List());
        }
        final pixels = (await image.toByteData())!;
        final underline = Color.lerp(
          Colors.grey,
          const Color(0xFFC5AE9C),
          0.78,
        )!.toARGB32();
        final line = tester
            .getRect(firstLine)
            .shift(-tester.getTopLeft(find.byKey(capture)));
        final y = (line.bottom * 2).floor() - 1;
        final paintRuns = <int>[];
        var run = 0;
        for (
          var x = (line.left * 2).round();
          x < (line.right * 2).round();
          x++
        ) {
          final rgba = pixels.getUint32((y * image.width + x) * 4);
          final argb = (rgba >>> 8) | ((rgba & 0xff) << 24);
          if ([0, 8, 16].every(
            (shift) =>
                (((argb >> shift) & 0xff) - ((underline >> shift) & 0xff))
                    .abs() <=
                2,
          )) {
            run++;
          } else if (run > 0) {
            paintRuns.add(run);
            run = 0;
          }
        }
        expect(paintRuns.length, greaterThan(5));
        expect(paintRuns, everyElement(inInclusiveRange(4, 6)));
      } finally {
        image.dispose();
      }
    });

    expect(await settings.select(HDLanguage.english), isTrue);
    await tester.pump();
    expect(namesOnScreen(), [
      ('Nexomancer', HDDialogueNameKind.person),
      ('LORE', HDDialogueNameKind.place),
      ('Continent', HDDialogueNameKind.place),
      ('MENACE', HDDialogueNameKind.place),
    ]);
  });

  testWidgets('두 줄로 나뉜 지명과 그 뒤의 인명을 표시한다', (tester) async {
    await tester.runAsync(
      () => host.addLog('${'가' * 26} 로어 대륙까지 네크로만서님이 오셨소. 해골을 보았소.'),
    );
    expect(namesOnScreen(), [
      ('로어', HDDialogueNameKind.place),
      ('대륙', HDDialogueNameKind.place),
      ('네크로만서', HDDialogueNameKind.person),
    ]);
  });
}
