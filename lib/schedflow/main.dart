/// SchedFlow Dart CLI Runner
/// ACS 311 - Principles of Programming Languages (Option 33: Timetable / Scheduling Language)
///
/// Usage:
///   dart run lib/schedflow/main.dart examples/valid/01_basic_schedule.sf
///   dart run lib/schedflow/main.dart --all examples/valid/02_conditionals.sf
library;

import 'dart:io';

import 'interpreter.dart';
import 'lexer.dart';
import 'parser.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln(
      'Usage: dart run lib/schedflow/main.dart [--tokens|--ast|--all] <file.sf>',
    );
    exit(1);
  }

  var showTokens = false;
  var showAst = false;
  String? filePath;

  for (final arg in args) {
    if (arg == '--tokens') {
      showTokens = true;
    } else if (arg == '--ast') {
      showAst = true;
    } else if (arg == '--all') {
      showTokens = true;
      showAst = true;
    } else {
      filePath = arg;
    }
  }

  if (filePath == null) {
    stderr.writeln('Error: No input .sf file provided.');
    exit(1);
  }

  final file = File(filePath);
  if (!file.existsSync()) {
    stderr.writeln('Error: File not found: $filePath');
    exit(1);
  }

  final source = file.readAsStringSync();
  try {
    // Stage 1: Lexical Analysis
    final tokens = SchedFlowLexer(source).tokenize();
    if (showTokens) {
      stdout.writeln('--- STAGE 1: TOKEN STREAM ---');
      for (final tok in tokens) {
        stdout.writeln('  $tok');
      }
      stdout.writeln();
    }

    // Stage 2 & 3: Syntax Analysis & AST Construction
    final ast = SchedFlowParser(tokens).parse();
    if (showAst) {
      stdout.writeln('--- STAGE 2 & 3: ABSTRACT SYNTAX TREE (AST) ---');
      stdout.writeln(formatAst(ast));
      stdout.writeln();
    }

    // Stage 4 & 5: Semantic Analysis & Execution
    final interpreter = SchedFlowInterpreter();
    final output = interpreter.run(ast);

    if (showTokens || showAst) {
      stdout.writeln('--- STAGE 4 & 5: EXECUTION OUTPUT ---');
    }
    for (final line in output) {
      stdout.writeln(line);
    }
  } on LexicalError catch (e) {
    stderr.writeln('ERROR: $e');
    exit(1);
  } on ParseError catch (e) {
    stderr.writeln('ERROR: $e');
    exit(1);
  } on SemanticError catch (e) {
    stderr.writeln('ERROR: $e');
    exit(1);
  }
}
