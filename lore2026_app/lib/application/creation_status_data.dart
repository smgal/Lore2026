import 'package:lore_world/lore_world.dart';

/// 캐릭터 생성 화면의 도트 눈금 능력치 한 줄.
class CreationStatEntry {
  const CreationStatEntry({
    required this.label,
    required this.value,
    this.max = 20,
  });

  final String label;
  final int value;
  final int max;
}

/// 캐릭터 생성 화면 우측 요약의 키-값 한 줄 (체력 지수 · 마법 지수 · 레벨 등).
class CreationMetaEntry {
  const CreationMetaEntry({required this.label, required this.value});

  final String label;
  final String value;
}

/// 캐릭터 생성 화면 상단에 표시할 구조화된 상태 시트 데이터 (시안 A).
///
/// 제1~3부 공통 캐릭터 만들기(능력치 분배 · 분배 확인 · 계급/기술 선택 ·
/// 최종 확인)와 제1부 초기 동료 확인에서 같은 시각 언어로 표시한다.
class CreationStatusData {
  const CreationStatusData({
    required this.family,
    required this.highlightTitle,
    this.highlightCaption,
    this.highlightSubtitle,
    this.primaryStats = const [],
    this.secondaryStats = const [],
    this.secondaryCaption,
    this.meta = const [],
    this.compactBanner = false,
  });

  /// 강조 포인트 색상 결정을 위한 계열.
  final Family family;

  /// 강조 블록의 주 제목 (예: `전투사 계열`, `기사`, 캐릭터 이름).
  final String highlightTitle;

  /// 강조 블록 상단의 작은 캡션 (예: `적성 계열`, `확정 계열`).
  final String? highlightCaption;

  /// 강조 블록 하단 또는 우측의 보조 설명.
  final String? highlightSubtitle;

  /// 좌측 기본 능력치 목록 (체력 · 정신력 · 집중력 · 인내력 · 저항력).
  final List<CreationStatEntry> primaryStats;

  /// 좌측 하단에 이어서 표시할 추가 능력치 목록 (민첩성 · 정확성 · 행운).
  final List<CreationStatEntry> secondaryStats;

  /// 추가 능력치 묶음의 작은 캡션.
  final String? secondaryCaption;

  /// 우측 하단 키-값 목록 (체력 지수 · 마법 지수 · 레벨).
  final List<CreationMetaEntry> meta;

  /// 상단 공간이 좁은 단계(계급 선택 · 기술 점수 분배)에서 1줄 배너만 표시.
  final bool compactBanner;
}
