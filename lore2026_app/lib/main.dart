import 'dart:async';

import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'application/dev/dev_mode.dart';
import 'application/language_settings.dart';
import 'application/title_flow.dart';
import 'hd_config.dart';
import 'hd_game_main.dart';
import 'presentation/game_layout.dart';
import 'presentation/screens/dev_page.dart';
import 'presentation/panels/window_view.dart';
import 'presentation/screens/character_creation_view.dart';
import 'presentation/screens/in_game_view.dart';
import 'presentation/screens/title_screen_view.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Flame.device.fullScreen();
  await Flame.device.setLandscape();

  // Window Manager setup for Windows/Desktop
  try {
    await windowManager.ensureInitialized();
    WindowOptions windowOptions = const WindowOptions(
      size: Size(816, 519), // Account for Windows borders (approx 16x39)
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.normal,
      title: "Lore Trilogy 2026",
    );
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  } catch (e) {
    debugPrint("WindowManager not available on this platform");
  }

  // 개발자 모드 — 웹은 주소의 ?dev=1, 실행은 --dart-define=LORE_DEV=true
  await HDDevMode().init(
    query: Uri.base.queryParameters['dev'],
    define: const bool.fromEnvironment('LORE_DEV'),
  );
  await HDLanguageSettings().loadResources();
  await HDLanguageSettings().init();

  runApp(const LoreApp());
}

class LoreApp extends StatelessWidget {
  const LoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: DevPage.navigatorKey,
      title: '또 다른 지식의 성전 3부작',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.black,
        fontFamily: 'DungGeunMo',
        fontFamilyFallback: [...HDConfig.scriptFonts, 'LanguageMenuCjk'],
      ),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    HDGameMain().addListener(_onGameChanged);
    _initGame();
  }

  @override
  void dispose() {
    HDGameMain().removeListener(_onGameChanged);
    super.dispose();
  }

  void _onGameChanged() {
    if (HDGameMain().map == null && HDGameMain().hasPendingNavigation) {
      _loadPendingMap();
    }
    // 맵이 놓이면 곧바로 보여 준다. 그 맵의 시작 스크립트가 장면(재판 같은)을
    // 대사와 키 기다림으로 돌리는데, 끝날 때까지 기다렸다 보여 주면 그 장면이
    // 통째로 가려진다.
    if (!_ready && HDGameMain().map != null && mounted) {
      setState(() => _ready = true);
    }
  }

  Future<void> _loadPendingMap() async {
    if (mounted) setState(() => _ready = false);
    await HDGameMain().navigateToPending();
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _initGame() async {
    await HDGameMain().init();
    // 맵 없이 켜진다 — 제목 화면을 연다. 편을 고르면 편 스크립트가
    // `LoadScript` 로 첫 맵을 정하고, 위의 [_onGameChanged] 가 받아 옮긴다.
    if (HDGameMain().map == null && !HDGameMain().hasPendingNavigation) {
      unawaited(HDTitleFlow().run());
    }
    if (mounted) {
      setState(() {
        _ready = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // 타이틀 화면 · 캐릭터 생성 화면 · 본 게임 화면을 완전히 별도의 뷰로
    // 전환한다. 본 게임의 4분할(지도·대화·일행 상태표·설명창)은 본 게임에
    // 들어간 뒤에만 나타난다.
    return Scaffold(
      backgroundColor: Colors.black,
      body: HDGameLayout(
        game: Stack(
          children: [
            ListenableBuilder(
              listenable: HDGameMain(),
              builder: (context, child) {
                return switch (HDGameMain().screenMode) {
                  HDScreenMode.title => TitleScreenView(
                    error: HDGameMain().errorMessage,
                  ),
                  HDScreenMode.characterCreation =>
                    const CharacterCreationView(),
                  HDScreenMode.inGame => const InGameView(),
                };
              },
            ),
            const HDWindowLayer(),
          ],
        ),
      ),
    );
  }
}
