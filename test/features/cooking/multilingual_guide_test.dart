import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/features/cooking/domain/entities/spoken_strings.dart';
import 'package:rescue_recipe/features/cooking/domain/entities/voice_command.dart';
import 'package:rescue_recipe/features/cooking/domain/utils/command_parser.dart';
import 'package:rescue_recipe/features/settings/domain/entities/user_preferences.dart';

void main() {
  group('Multilingual CommandParser Tests', () {
    test('Tamil next and previous commands match correctly', () {
      expect(CommandParser.parse('அடுத்து'), isA<CommandNext>());
      expect(CommandParser.parse('aduthu'), isA<CommandNext>());
      expect(CommandParser.parse('முந்தைய'), isA<CommandPrevious>());
      expect(CommandParser.parse('pinnaadi po'), isA<CommandPrevious>());
      expect(CommandParser.parse('திரும்ப சொல்லு'), isA<CommandRepeat>());
      expect(CommandParser.parse('நிறுத்து'), isA<CommandPause>());
      expect(CommandParser.parse('முடிந்தது'), isA<CommandFinish>());
    });

    test('Hindi commands match correctly', () {
      expect(CommandParser.parse('अगला'), isA<CommandNext>());
      expect(CommandParser.parse('aage'), isA<CommandNext>());
      expect(CommandParser.parse('पिछला'), isA<CommandPrevious>());
      expect(CommandParser.parse('peeche jao'), isA<CommandPrevious>());
      expect(CommandParser.parse('दोहराओ'), isA<CommandRepeat>());
      expect(CommandParser.parse('रुको'), isA<CommandPause>());
      expect(CommandParser.parse('हो गया'), isA<CommandFinish>());
    });
  });

  group('SpokenStrings UI & Speech Consistency', () {
    test('Every language returns non-empty step label and buttons', () {
      for (final lang in GuideLanguage.values) {
        expect(SpokenStrings.stepOfTotal(1, 5, lang).isNotEmpty, isTrue);
        expect(SpokenStrings.btnNext(lang).isNotEmpty, isTrue);
        expect(SpokenStrings.btnPrevious(lang).isNotEmpty, isTrue);
        expect(SpokenStrings.btnFinish(lang).isNotEmpty, isTrue);
        expect(SpokenStrings.voiceHint(lang).isNotEmpty, isTrue);
      }
    });
  });
}
