import 'package:lore_world/lore_world.dart';
import '../game_session.dart';
import '../scripting/script_engine_adapter.dart';

abstract final class DevTools {
  static const languages = [
    ('오크 글', 'ORC_SCRIPT', '{orc:글:가않감우 983으로?}'),
    ('오크 말', 'ORC_SPEECH', '{orc:말:이제, 앉을까!}'),
    ('트롤 글', 'TROLL_SCRIPT', '{tro:글:가않감우 983으로?}'),
    ('트롤 말', 'TROLL_SPEECH', '{tro:말:이제, 앉을까!}'),
    ('코볼트 글', 'KOBOLD_SCRIPT', '{kob:글:가않감우 983으로?}'),
    ('코볼트 말', 'KOBOLD_SPEECH', '{kob:말:이제, 앉을까!}'),
    ('드라코니안 글', 'DRACO_SCRIPT', '{dra:글:가않감우 983으로?}'),
    ('드라코니안 말', 'DRACO_SPEECH', '{dra:말:이제, 앉을까!}'),
  ];

  static String sample(String text) => HDScriptEngine().expand(text);

  static void toggleFlag(String key) {
    final option = HDGameSession().gameOption;
    if (option.flag(key)) {
      option.flags.remove(key);
    } else {
      option.flags[key] = true;
    }
    option.refresh();
  }

  static void recover(Member m) {
    m
      ..poison = 0
      ..unconscious = 0
      ..dead = 0
      ..hp = m.maxHp
      ..mp = m.maxMp;
  }
}
