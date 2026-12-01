/// SchedFlow Recursive-Descent Parser & AST Builder — Dart/Flutter Implementation
/// ACS 311 - Principles of Programming Languages (Option 33: Timetable / Scheduling Language)
///
/// Pipeline Stage 2 & 3:
///   Token Stream -> Grammar Rules -> Abstract Syntax Tree (AST)
library;

import 'lexer.dart';

sealed class AstNode {}

class ProgramNode extends AstNode {
  ProgramNode(this.statements);
  final List<AstNode> statements;
}

class LetNode extends AstNode {
  LetNode({required this.name, required this.expr, required this.line});
  final String name;
  final AstNode expr;
  final int line;
}

class ClassScheduleNode extends AstNode {
  ClassScheduleNode({
    required this.course,
    required this.room,
    required this.hour,
    required this.line,
  });
  final AstNode course;
  final AstNode room;
  final AstNode hour;
  final int line;
}

class ShowNode extends AstNode {
  ShowNode({required this.expr, required this.line});
  final AstNode expr;
  final int line;
}

class TimetableNode extends AstNode {
  TimetableNode({required this.line});
  final int line;
}

class IfNode extends AstNode {
  IfNode({
    required this.condition,
    required this.thenBody,
    this.elseBody,
    required this.line,
  });
  final AstNode condition;
  final List<AstNode> thenBody;
  final List<AstNode>? elseBody;
  final int line;
}

class RepeatNode extends AstNode {
  RepeatNode({required this.count, required this.body, required this.line});
  final AstNode count;
  final List<AstNode> body;
  final int line;
}

class WhileNode extends AstNode {
  WhileNode({required this.condition, required this.body, required this.line});
  final AstNode condition;
  final List<AstNode> body;
  final int line;
}

class BinaryOpNode extends AstNode {
  BinaryOpNode({
    required this.left,
    required this.op,
    required this.right,
    required this.line,
  });
  final AstNode left;
  final String op;
  final AstNode right;
  final int line;
}

class UnaryOpNode extends AstNode {
  UnaryOpNode({required this.op, required this.operand, required this.line});
  final String op;
  final AstNode operand;
  final int line;
}

class NumberNode extends AstNode {
  NumberNode({required this.value, required this.line});
  final int value;
  final int line;
}

class StringNode extends AstNode {
  StringNode({required this.value, required this.line});
  final String value;
  final int line;
}

class VarNode extends AstNode {
  VarNode({required this.name, required this.line});
  final String name;
  final int line;
}

class ParseError implements Exception {
  ParseError(this.message, this.line, this.column);

  final String message;
  final int line;
  final int column;

  @override
  String toString() => 'Syntax Error at line $line, column $column: $message';
}

class SchedFlowParser {
  SchedFlowParser(this.tokens);

  final List<Token> tokens;
  int _pos = 0;

  Token _current() => tokens[_pos];

  bool _match(List<TokenType> types) => types.contains(_current().type);

  Token _consume(TokenType expected, String message) {
    final tok = _current();
    if (tok.type == expected) {
      _pos++;
      return tok;
    }
    throw ParseError(
      '$message (found ${tok.type.name} "${tok.lexeme}")',
      tok.line,
      tok.column,
    );
  }

  void _skipNewlines() {
    while (_current().type == TokenType.newline) {
      _pos++;
    }
  }

  ProgramNode parse() {
    _skipNewlines();
    final statements = _parseStatementList([TokenType.eof]);
    _consume(TokenType.eof, 'Expected end of file');
    return ProgramNode(statements);
  }

  List<AstNode> _parseStatementList(List<TokenType> stopTokens) {
    final stmts = <AstNode>[];
    _skipNewlines();
    while (!_match(stopTokens)) {
      stmts.add(_parseStatement());
      if (_current().type == TokenType.newline) {
        _skipNewlines();
      } else if (!_match(stopTokens)) {
        final tok = _current();
        throw ParseError(
          'Expected newline after statement, found "${tok.lexeme}"',
          tok.line,
          tok.column,
        );
      }
    }
    return stmts;
  }

  AstNode _parseStatement() {
    final tok = _current();
    switch (tok.type) {
      case TokenType.letKw:
        return _parseLet();
      case TokenType.classKw:
        return _parseClass();
      case TokenType.showKw:
        return _parseShow();
      case TokenType.timetableKw:
        return _parseTimetable();
      case TokenType.ifKw:
        return _parseIf();
      case TokenType.repeatKw:
        return _parseRepeat();
      case TokenType.whileKw:
        return _parseWhile();
      default:
        throw ParseError(
          'Unexpected token "${tok.lexeme}" at start of statement',
          tok.line,
          tok.column,
        );
    }
  }

  LetNode _parseLet() {
    final letTok = _consume(TokenType.letKw, "Expected 'LET'");
    final ident = _consume(TokenType.identifier, "Expected variable name after 'LET'");
    _consume(TokenType.assign, "Expected '=' after variable '${ident.lexeme}'");
    final expr = _parseExpression();
    return LetNode(name: ident.lexeme, expr: expr, line: letTok.line);
  }

  ClassScheduleNode _parseClass() {
    final clsTok = _consume(TokenType.classKw, "Expected 'CLASS'");
    final course = _parseExpression();
    _consume(TokenType.roomKw, "Expected 'ROOM' in CLASS statement");
    final room = _parseExpression();
    _consume(TokenType.atKw, "Expected 'AT' in CLASS statement");
    final hour = _parseExpression();
    return ClassScheduleNode(
      course: course,
      room: room,
      hour: hour,
      line: clsTok.line,
    );
  }

  ShowNode _parseShow() {
    final showTok = _consume(TokenType.showKw, "Expected 'SHOW'");
    final expr = _parseExpression();
    return ShowNode(expr: expr, line: showTok.line);
  }

  TimetableNode _parseTimetable() {
    final ttTok = _consume(TokenType.timetableKw, "Expected 'TIMETABLE'");
    return TimetableNode(line: ttTok.line);
  }

  IfNode _parseIf() {
    final ifTok = _consume(TokenType.ifKw, "Expected 'IF'");
    final condition = _parseExpression();
    _consume(TokenType.thenKw, "Expected 'THEN' after IF condition");
    final thenBody = _parseStatementList([
      TokenType.elseKw,
      TokenType.endKw,
      TokenType.eof,
    ]);
    List<AstNode>? elseBody;
    if (_current().type == TokenType.elseKw) {
      _consume(TokenType.elseKw, "Expected 'ELSE'");
      elseBody = _parseStatementList([TokenType.endKw, TokenType.eof]);
    }
    _consume(TokenType.endKw, "Expected 'END' to close IF block");
    return IfNode(
      condition: condition,
      thenBody: thenBody,
      elseBody: elseBody,
      line: ifTok.line,
    );
  }

  RepeatNode _parseRepeat() {
    final repTok = _consume(TokenType.repeatKw, "Expected 'REPEAT'");
    final count = _parseExpression();
    _consume(TokenType.doKw, "Expected 'DO' after REPEAT count");
    final body = _parseStatementList([TokenType.endKw, TokenType.eof]);
    _consume(TokenType.endKw, "Expected 'END' to close REPEAT loop");
    return RepeatNode(count: count, body: body, line: repTok.line);
  }

  WhileNode _parseWhile() {
    final whTok = _consume(TokenType.whileKw, "Expected 'WHILE'");
    final condition = _parseExpression();
    _consume(TokenType.doKw, "Expected 'DO' after WHILE condition");
    final body = _parseStatementList([TokenType.endKw, TokenType.eof]);
    _consume(TokenType.endKw, "Expected 'END' to close WHILE loop");
    return WhileNode(condition: condition, body: body, line: whTok.line);
  }

  AstNode _parseExpression() => _parseComparison();

  AstNode _parseComparison() {
    final left = _parseAdditive();
    if (_match([
      TokenType.eq,
      TokenType.neq,
      TokenType.lt,
      TokenType.lte,
      TokenType.gt,
      TokenType.gte,
    ])) {
      final opTok = _current();
      _pos++;
      final right = _parseAdditive();
      return BinaryOpNode(left: left, op: opTok.lexeme, right: right, line: opTok.line);
    }
    return left;
  }

  AstNode _parseAdditive() {
    var node = _parseTerm();
    while (_match([TokenType.plus, TokenType.minus])) {
      final opTok = _current();
      _pos++;
      final right = _parseTerm();
      node = BinaryOpNode(left: node, op: opTok.lexeme, right: right, line: opTok.line);
    }
    return node;
  }

  AstNode _parseTerm() {
    var node = _parseFactor();
    while (_match([TokenType.star, TokenType.slash])) {
      final opTok = _current();
      _pos++;
      final right = _parseFactor();
      node = BinaryOpNode(left: node, op: opTok.lexeme, right: right, line: opTok.line);
    }
    return node;
  }

  AstNode _parseFactor() {
    final tok = _current();
    if (tok.type == TokenType.minus) {
      _pos++;
      return UnaryOpNode(op: '-', operand: _parseFactor(), line: tok.line);
    }
    if (tok.type == TokenType.number) {
      _pos++;
      return NumberNode(value: tok.value! as int, line: tok.line);
    }
    if (tok.type == TokenType.string) {
      _pos++;
      return StringNode(value: tok.value! as String, line: tok.line);
    }
    if (tok.type == TokenType.identifier) {
      _pos++;
      return VarNode(name: tok.lexeme, line: tok.line);
    }
    if (tok.type == TokenType.lparen) {
      _pos++;
      final expr = _parseExpression();
      _consume(TokenType.rparen, "Expected ')' after expression");
      return expr;
    }
    throw ParseError(
      'Expected expression, found ${tok.type.name} "${tok.lexeme}"',
      tok.line,
      tok.column,
    );
  }
}

/// Formats an AST into a readable indented tree for demos and reports.
String formatAst(AstNode node, [int indent = 0]) {
  final pad = '  ' * indent;
  return switch (node) {
    ProgramNode(:final statements) =>
      ['${pad}Program', for (final s in statements) formatAst(s, indent + 1)].join('\n'),
    LetNode(:final name, :final expr) =>
      '${pad}Let(var=$name)\n${formatAst(expr, indent + 1)}',
    ClassScheduleNode(:final course, :final room, :final hour) =>
      '${pad}ClassSchedule\n'
          '$pad  course:\n${formatAst(course, indent + 2)}\n'
          '$pad  room:\n${formatAst(room, indent + 2)}\n'
          '$pad  at:\n${formatAst(hour, indent + 2)}',
    ShowNode(:final expr) => '${pad}Show\n${formatAst(expr, indent + 1)}',
    TimetableNode() => '${pad}Timetable()',
    IfNode(:final condition, :final thenBody, :final elseBody) => [
        '${pad}If',
        '$pad  condition:',
        formatAst(condition, indent + 2),
        '$pad  then:',
        for (final s in thenBody) formatAst(s, indent + 2),
        if (elseBody != null) ...[
          '$pad  else:',
          for (final s in elseBody) formatAst(s, indent + 2),
        ],
      ].join('\n'),
    RepeatNode(:final count, :final body) => [
        '${pad}Repeat',
        '$pad  count:',
        formatAst(count, indent + 2),
        '$pad  body:',
        for (final s in body) formatAst(s, indent + 2),
      ].join('\n'),
    WhileNode(:final condition, :final body) => [
        '${pad}While',
        '$pad  condition:',
        formatAst(condition, indent + 2),
        '$pad  body:',
        for (final s in body) formatAst(s, indent + 2),
      ].join('\n'),
    BinaryOpNode(:final left, :final op, :final right) =>
      '${pad}BinaryOp($op)\n${formatAst(left, indent + 1)}\n${formatAst(right, indent + 1)}',
    UnaryOpNode(:final op, :final operand) =>
      '${pad}UnaryOp($op)\n${formatAst(operand, indent + 1)}',
    NumberNode(:final value) => '${pad}Number($value)',
    StringNode(:final value) => "${pad}String('$value')",
    VarNode(:final name) => '${pad}Var($name)',
  };
}
