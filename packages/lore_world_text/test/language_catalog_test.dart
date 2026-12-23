import 'package:test/test.dart';

import '../../../tools/lore_language_catalog.dart' as catalog;

void main() {
  test('출력용 JoinString은 완성된 문장만 추출한다', () {
    expect(
      catalog.extractCm2Messages('''
finder.assign(Player::GetName(who))
Talk(JoinString("갑자기 일행의 제일 뒤에 있던 ", Josa(finder, "이/가"), " 뭔가를 발견하고 일행을 불러 세웠다."))
'''),
      ['갑자기 일행의 제일 뒤에 있던 {arg0} 뭔가를 발견하고 일행을 불러 세웠다.'],
    );
    expect(
      catalog.extractCm2Messages('''
if (Equal(who, 1))
  Talk(JoinString("가디안 레프트의 마법 독화살은 일행 중 가장 민첩성이 낮은 ", JoinString(Player::GetName(who), "에게"), " 명중했다."))
'''),
      ['가디안 레프트의 마법 독화살은 일행 중 가장 민첩성이 낮은 {arg0}에게 명중했다.'],
    );
  });

  test('변수의 원문과 화자명, 선택지, 적 이름은 보존한다', () {
    expect(
      catalog.extractCm2Messages('''
sealMessage.assign("당신은 빨리 이곳을 나가시오.")
NPC::ArrivalSay(sealMessage)
Say("로드안", "안녕하시오.")
Select::Add("가")
enemyName.assign("오크")
'''),
      ['당신은 빨리 이곳을 나가시오.', '로드안', '안녕하시오.', '가', '오크'],
    );
  });

  test('완성된 문장의 빈 번역과 누락된 치환 인자를 거부한다', () {
    const clue = r'갑자기 일행의 제일 뒤에 있던 {$finder:이/가} 뭔가를 발견하고 일행을 불러 세웠다.';
    expect(catalog.translationError(clue, ''), isNotNull);
    expect(
      catalog.translationError(clue, 'Suddenly, someone noticed something.'),
      isNotNull,
    );
    expect(
      catalog.translationError(
        clue,
        r'Suddenly, {$finder:이/가} noticed something.',
      ),
      isNull,
    );
    const source = r'{orc:말:{$finder:이/가} 발견했다.}';
    expect(catalog.translationError(source, ''), isNotNull);
    expect(catalog.translationError(source, '{orc:말:Found it.}'), isNotNull);
    expect(
      catalog.translationError(source, r'{$finder:이/가} {orc:말:Found it.}'),
      isNotNull,
    );
    expect(
      catalog.translationError(source, r'{orc:글:Found it, {$finder:이/가}.}'),
      isNotNull,
    );
    expect(
      catalog.translationError(source, r'{orc:말:Found it, {$finder:이/가}.}'),
      isNull,
    );
  });
}
