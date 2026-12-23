library cm2_script;

export 'src/ast.dart';
export 'src/parser.dart'
    show
        parseScript,
        parseCommand,
        stripComment,
        joinStringTemplate,
        cm2TemplateSlot,
        cm2LanguageTag;
export 'src/cm2_script.dart';
