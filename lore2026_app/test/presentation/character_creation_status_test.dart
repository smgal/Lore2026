import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/creation_status_data.dart';
import 'package:lore2026_app/application/title_flow.dart';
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

  testWidgets('시안 A 5대 능력치 + 계열 강조 시트가 오버플로 없이 그려진다', (tester) async {
    HDTitleFlow().setCreationStatusForTest(
      const CreationStatusData(
        family: Family.fighter,
        highlightCaption: '적성 계열',
        highlightTitle: '전투사 계열',
        primaryStats: [
          CreationStatEntry(label: '체력', value: 20),
          CreationStatEntry(label: '정신력', value: 14),
          CreationStatEntry(label: '집중력', value: 7),
          CreationStatEntry(label: '인내력', value: 9),
          CreationStatEntry(label: '저항력', value: 5),
        ],
        meta: [
          CreationMetaEntry(label: '체력 지수', value: '90'),
          CreationMetaEntry(label: '마법 지수', value: '0'),
          CreationMetaEntry(label: '레벨', value: '1'),
        ],
      ),
    );

    await pumpView(tester);

    expect(find.byType(CreationStatusSheet), findsOneWidget);
    expect(find.text('전투사 계열'), findsOneWidget);
    expect(find.text('적성 계열'), findsOneWidget);
    expect(find.text('체력 지수'), findsOneWidget);
    expect(find.text('마법 지수'), findsOneWidget);
    expect(find.text('레벨'), findsOneWidget);
    expect(find.textContaining(':'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('분배 능력치 포함 8종 스탯 시트가 오버플로 없이 그려진다', (tester) async {
    HDTitleFlow().setCreationStatusForTest(
      const CreationStatusData(
        family: Family.mage,
        highlightCaption: '마법사 계열 · 마법사',
        highlightTitle: '실리안',
        highlightSubtitle: '남성',
        primaryStats: [
          CreationStatEntry(label: '체력', value: 8),
          CreationStatEntry(label: '정신력', value: 19),
          CreationStatEntry(label: '집중력', value: 17),
          CreationStatEntry(label: '인내력', value: 7),
          CreationStatEntry(label: '저항력', value: 14),
        ],
        secondaryCaption: '분배 능력치',
        secondaryStats: [
          CreationStatEntry(label: '민첩성', value: 14),
          CreationStatEntry(label: '정확성', value: 12),
          CreationStatEntry(label: '행운', value: 14),
        ],
        meta: [
          CreationMetaEntry(label: '체력 지수', value: '42'),
          CreationMetaEntry(label: '마법 지수', value: '85'),
          CreationMetaEntry(label: '레벨', value: '1'),
        ],
      ),
    );

    await pumpView(tester);

    expect(find.text('실리안'), findsOneWidget);
    expect(find.text('분배 능력치'), findsOneWidget);
    expect(find.text('민첩성'), findsOneWidget);
    expect(find.text('정확성'), findsOneWidget);
    expect(find.text('행운'), findsOneWidget);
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
