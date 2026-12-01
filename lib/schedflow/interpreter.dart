/// SchedFlow Semantic Analyzer & Interpreter — Dart/Flutter Implementation
/// ACS 311 - Principles of Programming Languages (Option 33: Timetable / Scheduling Language)
///
/// Pipeline Stage 4 & 5:
///   AST -> Semantic Checks -> Execution & Output
library;

import 'parser.dart';

class SemanticError implements Exception {
  SemanticError(this.message, this.line);

  final String message;
  final int line;

  @override
  String toString() => 'Semantic Error at line $line: $message';
}

class ScheduledClass {
  const ScheduledClass({
    required this.course,
    required this.room,
    required this.hour,
    required this.line,
  });

  final String course;
  final String room;
  final int hour;
  final int line;
}

/// Stage 4: Static Semantic Analyzer
class SchedFlowSemanticAnalyzer {
  void check(ProgramNode program) {
    final declared = <String>{};
    for (final stmt in program.statements) {
      _checkStmt(stmt, declared);
    }
  }

  void _checkStmt(AstNode node, Set<String> scope) {
    switch (node) {
      case LetNode(:final name, :final expr):
        _checkExpr(expr, scope);
        scope.add(name);
      case ClassScheduleNode(:final course, :final room, :final hour):
        _checkExpr(course, scope);
        _checkExpr(room, scope);
        _checkExpr(hour, scope);
      case ShowNode(:final expr):
        _checkExpr(expr, scope);
      case TimetableNode():
        break;
      case IfNode(:final condition, :final thenBody, :final elseBody):
        _checkExpr(condition, scope);
        final thenScope = Set<String>.from(scope);
        for (final s in thenBody) {
          _checkStmt(s, thenScope);
        }
        if (elseBody != null) {
          final elseScope = Set<String>.from(scope);
          for (final s in elseBody) {
            _checkStmt(s, elseScope);
          }
          scope.addAll(thenScope.intersection(elseScope));
        }
      case RepeatNode(:final count, :final body):
        _checkExpr(count, scope);
        final loopScope = Set<String>.from(scope);
        for (final s in body) {
          _checkStmt(s, loopScope);
        }
      case WhileNode(:final condition, :final body):
        _checkExpr(condition, scope);
        final loopScope = Set<String>.from(scope);
        for (final s in body) {
          _checkStmt(s, loopScope);
        }
      default:
        break;
    }
  }

  void _checkExpr(AstNode node, Set<String> scope) {
    switch (node) {
      case VarNode(:final name, :final line):
        if (!scope.contains(name)) {
          throw SemanticError("Variable '$name' used before declaration", line);
        }
      case BinaryOpNode(:final left, :final right):
        _checkExpr(left, scope);
        _checkExpr(right, scope);
      case UnaryOpNode(:final operand):
        _checkExpr(operand, scope);
      case NumberNode() || StringNode():
        break;
      default:
        break;
    }
  }
}

/// Stage 5: Interpreter (Execution Engine)
class SchedFlowInterpreter {
  static const int maxLoopIterations = 10000;

  final Map<String, Object> env = {};
  final List<ScheduledClass> schedule = [];
  final Map<String, String> _bookedSlots = {};
  final List<String> output = [];

  List<String> run(ProgramNode program) {
    SchedFlowSemanticAnalyzer().check(program);
    for (final stmt in program.statements) {
      _execStmt(stmt);
    }
    return output;
  }

  void _execStmt(AstNode node) {
    switch (node) {
      case LetNode(:final name, :final expr):
        env[name] = _evalExpr(expr);

      case ClassScheduleNode(:final course, :final room, :final hour, :final line):
        final courseVal = _evalExpr(course);
        final roomVal = _evalExpr(room);
        final hourVal = _evalExpr(hour);

        if (courseVal is! String || courseVal.trim().isEmpty) {
          throw SemanticError(
            'CLASS course name must be a non-empty string',
            line,
          );
        }
        if (hourVal is! int) {
          throw SemanticError(
            'CLASS time (AT) must be an integer hour (0-23), got $hourVal',
            line,
          );
        }
        if (hourVal < 0 || hourVal > 23) {
          throw SemanticError(
            'Invalid class hour $hourVal: must be between 0 and 23',
            line,
          );
        }

        final roomStr = roomVal.toString();
        final slotKey = '$roomStr@$hourVal';
        if (_bookedSlots.containsKey(slotKey)) {
          final existing = _bookedSlots[slotKey]!;
          final hh = hourVal.toString().padLeft(2, '0');
          throw SemanticError(
            "Schedule conflict: Room $roomStr at $hh:00 is already booked for '$existing'",
            line,
          );
        }

        _bookedSlots[slotKey] = courseVal;
        schedule.add(
          ScheduledClass(course: courseVal, room: roomStr, hour: hourVal, line: line),
        );
        final hh = hourVal.toString().padLeft(2, '0');
        output.add('[SCHEDULED] $courseVal -> Room $roomStr at $hh:00');

      case ShowNode(:final expr):
        final val = _evalExpr(expr);
        if (val is bool) {
          output.add(val ? 'TRUE' : 'FALSE');
        } else {
          output.add(val.toString());
        }

      case TimetableNode():
        if (schedule.isEmpty) {
          output.add('Timetable is empty.');
        } else {
          final sorted = [...schedule]
            ..sort((a, b) {
              final cmp = a.hour.compareTo(b.hour);
              return cmp != 0 ? cmp : a.room.compareTo(b.room);
            });
          output.add('=== TIMETABLE ===');
          for (final entry in sorted) {
            final hh = entry.hour.toString().padLeft(2, '0');
            output.add('  $hh:00 | Room ${entry.room.padRight(6)} | ${entry.course}');
          }
          output.add('=================');
        }

      case IfNode(:final condition, :final thenBody, :final elseBody):
        if (_isTruthy(_evalExpr(condition))) {
          for (final s in thenBody) {
            _execStmt(s);
          }
        } else if (elseBody != null) {
          for (final s in elseBody) {
            _execStmt(s);
          }
        }

      case RepeatNode(:final count, :final body, :final line):
        final countVal = _evalExpr(count);
        if (countVal is! int) {
          throw SemanticError(
            'REPEAT count must be an integer, got $countVal',
            line,
          );
        }
        if (countVal < 0) {
          throw SemanticError('REPEAT count cannot be negative ($countVal)', line);
        }
        if (countVal > maxLoopIterations) {
          throw SemanticError(
            'REPEAT count $countVal exceeds safety limit ($maxLoopIterations)',
            line,
          );
        }
        for (var i = 0; i < countVal; i++) {
          for (final s in body) {
            _execStmt(s);
          }
        }

      case WhileNode(:final condition, :final body, :final line):
        var iterations = 0;
        while (_isTruthy(_evalExpr(condition))) {
          iterations++;
          if (iterations > maxLoopIterations) {
            throw SemanticError(
              'WHILE loop exceeded maximum iterations (possible infinite loop)',
              line,
            );
          }
          for (final s in body) {
            _execStmt(s);
          }
        }

      default:
        break;
    }
  }

  bool _isTruthy(Object val) {
    if (val is bool) return val;
    if (val is int) return val != 0;
    if (val is String) return val.isNotEmpty;
    return false;
  }

  Object _evalExpr(AstNode node) {
    switch (node) {
      case NumberNode(:final value):
        return value;
      case StringNode(:final value):
        return value;
      case VarNode(:final name, :final line):
        if (!env.containsKey(name)) {
          throw SemanticError("Variable '$name' used before declaration", line);
        }
        return env[name]!;
      case UnaryOpNode(:final op, :final operand, :final line):
        final val = _evalExpr(operand);
        if (op == '-') {
          if (val is! int) {
            throw SemanticError("Unary '-' requires an integer, got $val", line);
          }
          return -val;
        }
        throw SemanticError("Unsupported unary operator '$op'", line);
      case BinaryOpNode(:final left, :final op, :final right, :final line):
        final l = _evalExpr(left);
        final r = _evalExpr(right);
        return _applyBinary(op, l, r, line);
      default:
        throw SemanticError('Unknown expression node: $node', 0);
    }
  }

  Object _applyBinary(String op, Object left, Object right, int line) {
    if (op == '+') {
      if (left is String || right is String) {
        return '$left$right';
      }
      if (left is int && right is int) {
        return left + right;
      }
      throw SemanticError("Cannot apply '+' to $left and $right", line);
    }
    if (op == '-' || op == '*' || op == '/') {
      if (left is! int || right is! int) {
        throw SemanticError(
          "Operator '$op' requires integers, got $left and $right",
          line,
        );
      }
      if (op == '-') return left - right;
      if (op == '*') return left * right;
      if (right == 0) {
        throw SemanticError('Division by zero', line);
      }
      return left ~/ right;
    }
    if (op == '==') return left == right;
    if (op == '!=') return left != right;

    if (op == '<' || op == '<=' || op == '>' || op == '>=') {
      if (left is! int || right is! int) {
        throw SemanticError(
          "Comparison '$op' requires integers, got $left and $right",
          line,
        );
      }
      if (op == '<') return left < right;
      if (op == '<=') return left <= right;
      if (op == '>') return left > right;
      return left >= right;
    }

    throw SemanticError("Unsupported operator '$op'", line);
  }
}
