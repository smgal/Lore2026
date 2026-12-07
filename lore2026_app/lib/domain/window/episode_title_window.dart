import 'selection_window_data.dart';

enum TitlePhase { opening, menu, staff, creationIntro }

class HDEpisodeTitleWindow extends HDSelectionWindow {
  HDEpisodeTitleWindow(this.episode, this.lines)
    : super(
        choices: episode == 3
            ? const [
                '',
                '새로운 캐릭터 만들기',
                '이전의 게임 계속하기',
                '전편의  줄거리  요약',
                '이 게임 제작의  개요',
                ' 편 선택으로 돌아가기 ',
              ]
            : const [
                '',
                '1] 새로운 주인공을 생성 시킴',
                '2] 이전의 게임을 재개 시킴',
                '3] 편 선택으로 돌아감',
              ],
        selectedIndex: episode == 3 ? 2 : 1,
      );

  final int episode;
  final List<String> lines;
  TitlePhase phase = TitlePhase.opening;

  bool cursorMoved = false;

  @override
  void moveCursor(int delta) {
    // The original numbered menus have no cursor until keyboard navigation.
    if (episode != 3 && !cursorMoved) {
      selectedIndex = delta < 0 ? enabledCount : 1;
      delta = 0;
    }
    cursorMoved = true;
    super.moveCursor(delta);
  }

  void advance() {
    if (!isVisible) return;
    if (phase == TitlePhase.creationIntro) {
      hide();
      super.confirm();
      return;
    }
    cursorMoved = false;
    phase = phase == TitlePhase.opening ? TitlePhase.menu : TitlePhase.opening;
    selectedIndex = episode == 3 ? 2 : 1;
    notifyListeners();
  }

  @override
  void confirm() {
    if (episode != 3 && !cursorMoved) {
      moveCursor(0);
      return;
    }
    choose(selectedIndex);
  }

  @override
  void cancel() {
    if (!isVisible) return;
    hide();
    super.cancel();
  }

  void choose(int index) {
    if (!isVisible ||
        phase != TitlePhase.menu ||
        index < 1 ||
        index > enabledCount) {
      return;
    }
    selectedIndex = index;
    if (index == enabledCount) {
      cancel();
    } else if (index == 1 && episode == 1) {
      phase = TitlePhase.creationIntro;
      notifyListeners();
    } else if (index <= 2) {
      hide();
      super.confirm();
    } else {
      // MYSTTITL의 Introduce_preGame은 빈 루틴이라 즉시 타이틀을 다시 연다.
      phase = index == 4 ? TitlePhase.staff : TitlePhase.opening;
      notifyListeners();
    }
  }
}
