import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/creation_status_data.dart';
import 'package:lore2026_app/application/title_flow.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/presentation/screens/character_creation_view.dart';

void main() {
  tearDown(() => HDTitleFlow().setCreationStatusForTest(null));

  Future<void> pumpView(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: CharacterCreationView()),
      ),
    );
    await tester.pump();
  }

  const baseStats = [
    CreationStatEntry(label: '체력', value: 20),
    CreationStatEntry(label: '정신력', value: 14),
    CreationStatEntry(label: '집중력', value: 7),
    CreationStatEntry(label: '인내력', value: 9),
    CreationStatEntry(label: '저항력', value: 5),
  ];

  const baseMeta = [
    CreationMetaEntry(label: '체력 지수', value: '90'),
    CreationMetaEntry(label: '마법 지수', value: '0'),
    CreationMetaEntry(label: '레벨', value: '1'),
  ];

  testWidgets('시안 A 5대 능력치 시트가 기본 폰트 크기(16)로 오버플로 없이 그려진다', (tester) async {
    HDTitleFlow().setCreationStatusForTest(
      const CreationStatusData(
        family: Family.fighter,
        highlightCaption: '적성 계열',
        highlightTitle: '전투사 계열',
        primaryStats: baseStats,
        meta: baseMeta,
      ),
    );

    await pumpView(tester);

    expect(find.byType(CreationStatusSheet), findsOneWidget);
    expect(find.text('전투사 계열'), findsOneWidget);
    expect(find.textContaining(':'), findsNothing);
    expect(
      tester.widget<Text>(find.text('체력')).style?.fontSize,
      HDConfig.consoleFontSize,
    );
    expect(
      tester.widget<Text>(find.text('체력 지수')).style?.fontSize,
      HDConfig.consoleFontSize,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('분배 능력치가 추가되어도 기존 5대 능력치 위치와 행간이 변하지 않는다', (tester) async {
    HDTitleFlow().setCreationStatusForTest(
      const CreationStatusData(
        family: Family.fighter,
        highlightCaption: '적성 계열',
        highlightTitle: '전투사 계열',
        primaryStats: baseStats,
        meta: baseMeta,
      ),
    );
    await pumpView(tester);

    final strBefore = tester.getTopLeft(find.text('체력')).dy;
    final resBefore = tester.getTopLeft(find.text('저항력')).dy;

    HDTitleFlow().setCreationStatusForTest(
      const CreationStatusData(
        family: Family.fighter,
        highlightCaption: '적성 계열',
        highlightTitle: '전투사 계열',
        primaryStats: baseStats,
        secondaryStats: [
          CreationStatEntry(label: '민첩성', value: 14),
          CreationStatEntry(label: '정확성', value: 12),
          CreationStatEntry(label: '행운', value: 14),
        ],
        meta: baseMeta,
      ),
    );
    await tester.pump();

    expect(tester.getTopLeft(find.text('체력')).dy, strBefore);
    expect(tester.getTopLeft(find.text('저항력')).dy, resBefore);
    expect(
      tester.widget<Text>(find.text('정확성')).style?.fontSize,
      HDConfig.consoleFontSize,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('계급 선택 · 기술 점수 분배용 컴팩트 배너가 오버플로 없이 그려진다', (tester) async {
    HDTitleFlow().setCreationStatusForTest(
      const CreationStatusData(
        family: Family.fighter,
        highlightCaption: '적성 계열',
        highlightTitle: '전투사 계열',
        highlightSubtitle: '계급을 고르십시오',
        compactBanner: true,
      ),
    );

    await pumpView(tester);

    expect(find.text('전투사 계열'), findsOneWidget);
    expect(find.text('계급을 고르십시오'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
