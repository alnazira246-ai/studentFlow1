import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studentflow/schedflow/interpreter.dart';
import 'package:studentflow/schedflow/lexer.dart';
import 'package:studentflow/schedflow/parser.dart';

List<String> execute(String code) {
  final tokens = SchedFlowLexer(code).tokenize();
  final ast = SchedFlowParser(tokens).parse();
  return SchedFlowInterpreter().run(ast);
}

void main() {
  group('SchedFlow Lexer', () {
    test('tokenizes keywords, identifiers, numbers, strings, and operators', () {
      final tokens = SchedFlowLexer(
        'LET x = 10\nIF x >= 5 THEN\nSHOW "OK"\nEND',
      ).tokenize();
      final types = tokens
          .where((t) => t.type != TokenType.newline)
          .map((t) => t.type)
          .toList();
      expect(types, [
        TokenType.letKw,
        TokenType.identifier,
        TokenType.assign,
        TokenType.number,
        TokenType.ifKw,
        TokenType.identifier,
        TokenType.gte,
        TokenType.number,
        TokenType.thenKw,
        TokenType.showKw,
        TokenType.string,
        TokenType.endKw,
        TokenType.eof,
      ]);
    });

    test('rejects illegal characters with LexicalError', () {
      expect(
        () => SchedFlowLexer('LET @room = 5').tokenize(),
        throwsA(isA<LexicalError>()),
      );
    });

    test('rejects unterminated string with LexicalError', () {
      expect(
        () => SchedFlowLexer('SHOW "ACS311').tokenize(),
        throwsA(isA<LexicalError>()),
      );
    });
  });

  group('SchedFlow Parser & AST', () {
    test('enforces arithmetic operator precedence and parentheses', () {
      expect(execute('SHOW 10 + 5 * 2\nSHOW (10 + 5) * 2'), ['20', '30']);
    });

    test('formats readable AST for CLASS scheduling', () {
      final tokens = SchedFlowLexer('CLASS "ACS311" ROOM 5 AT 10').tokenize();
      final ast = SchedFlowParser(tokens).parse();
      final tree = formatAst(ast);
      expect(tree, contains('Program'));
      expect(tree, contains('ClassSchedule'));
      expect(tree, contains("String('ACS311')"));
    });

    test('rejects missing = with ParseError', () {
      final tokens = SchedFlowLexer('LET room 5').tokenize();
      expect(() => SchedFlowParser(tokens).parse(), throwsA(isA<ParseError>()));
    });

    test('rejects unclosed IF block with ParseError', () {
      final tokens = SchedFlowLexer('IF 1 == 1 THEN\nSHOW "hi"').tokenize();
      expect(() => SchedFlowParser(tokens).parse(), throwsA(isA<ParseError>()));
    });
  });

  group('SchedFlow Semantics & Interpreter', () {
    test('rejects undeclared variables with SemanticError', () {
      expect(() => execute('SHOW unknown_var'), throwsA(isA<SemanticError>()));
    });

    test('rejects division by zero with SemanticError', () {
      expect(() => execute('LET x = 10 / 0'), throwsA(isA<SemanticError>()));
    });

    test('rejects invalid class hour (>23) with SemanticError', () {
      expect(
        () => execute('CLASS "ACS311" ROOM 5 AT 25'),
        throwsA(isA<SemanticError>()),
      );
    });

    test('detects room double-booking conflict with SemanticError', () {
      expect(
        () => execute('CLASS "ACS311" ROOM 5 AT 10\nCLASS "MAT210" ROOM 5 AT 10'),
        throwsA(isA<SemanticError>()),
      );
    });

    test('executes IF/ELSE, REPEAT, and WHILE correctly', () {
      final out = execute('''
LET total = 0
REPEAT 3 DO
  LET total = total + 2
END
WHILE total < 10 DO
  LET total = total + 1
END
IF total == 10 THEN
  SHOW "DONE:" + total
ELSE
  SHOW "WRONG"
END
''');
      expect(out, ['DONE:10']);
    });
  });

  group('SchedFlow Example Files (5 valid + 5 invalid)', () {
    test('all 5 valid example programs execute cleanly', () {
      final dir = Directory('examples/valid');
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.sf'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      expect(files.length, greaterThanOrEqualTo(5));
      for (final file in files) {
        final out = execute(file.readAsStringSync());
        expect(out, isNotEmpty, reason: 'No output for ${file.path}');
      }
    });

    test('all 5 invalid example programs fail at expected stage', () {
      expect(
        () => execute(File('examples/invalid/01_lexical_illegal_char.sf').readAsStringSync()),
        throwsA(isA<LexicalError>()),
      );
      expect(
        () => execute(File('examples/invalid/02_lexical_unterminated_string.sf').readAsStringSync()),
        throwsA(isA<LexicalError>()),
      );
      expect(
        () => execute(File('examples/invalid/03_syntax_missing_assign.sf').readAsStringSync()),
        throwsA(isA<ParseError>()),
      );
      expect(
        () => execute(File('examples/invalid/04_semantic_undeclared_var.sf').readAsStringSync()),
        throwsA(isA<SemanticError>()),
      );
      expect(
        () => execute(File('examples/invalid/05_semantic_room_conflict.sf').readAsStringSync()),
        throwsA(isA<SemanticError>()),
      );
    });
  });
}

