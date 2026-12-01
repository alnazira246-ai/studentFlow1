import 'package:flutter/material.dart';

import '../schedflow/interpreter.dart';
import '../schedflow/lexer.dart';
import '../schedflow/parser.dart';

/// Interactive playground for SchedFlow (ACS 311 Option 33: Timetable Language).
/// Lets students run scripts and inspect Tokens, AST, Semantics, and Output live.
class SchedFlowScreen extends StatefulWidget {
  const SchedFlowScreen({super.key});

  @override
  State<SchedFlowScreen> createState() => _SchedFlowScreenState();
}

class _SchedFlowScreenState extends State<SchedFlowScreen> {
  static const Map<String, String> _presets = {
    'Valid: Basic Schedule': '''# Variables, arithmetic & CLASS scheduling
LET base_hour = 8
LET lab_room = 5
LET duration = 2

CLASS "ACS311" ROOM lab_room AT base_hour
CLASS "MAT210" ROOM 12 AT base_hour + duration
SHOW "Total hours: " + (duration * 2)
TIMETABLE''',
    'Valid: IF / ELSE': '''# Conditional room allocation
LET students = 65
LET course = "ACS311"

IF students >= 50 THEN
    SHOW "Large class -> Lecture Hall"
    CLASS course ROOM "LT1" AT 10
ELSE
    SHOW "Standard class -> Room 5"
    CLASS course ROOM 5 AT 10
END
TIMETABLE''',
    'Valid: REPEAT Loop': '''# Schedule 3 consecutive lab slots
LET slot = 9
LET session = 1

REPEAT 3 DO
    CLASS "ACS311 Lab " + session ROOM "LAB3" AT slot
    LET slot = slot + 2
    LET session = session + 1
END
TIMETABLE''',
    'Error: Lexical (@)': '''# Illegal character in identifier
LET @room = 5
CLASS "ACS311" ROOM @room AT 10''',
    'Error: Syntax (no =)': '''# Missing assignment operator
LET room 5
CLASS "ACS311" ROOM room AT 10''',
    'Error: Semantic (Conflict)': '''# Double-booking same room & hour
CLASS "ACS311" ROOM 5 AT 10
CLASS "MAT210" ROOM 5 AT 10
TIMETABLE''',
  };

  late final TextEditingController _controller = TextEditingController(
    text: _presets.values.first,
  );

  String _outputText = '';
  String _tokensText = '';
  String _astText = '';
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _runCode();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _runCode() {
    final source = _controller.text;
    var tokensOut = '';
    var astOut = '';
    var execOut = '';
    String? err;

    try {
      final tokens = SchedFlowLexer(source).tokenize();
      tokensOut = tokens.map((t) => t.toString()).join('\n');

      final ast = SchedFlowParser(tokens).parse();
      astOut = formatAst(ast);

      final interpreter = SchedFlowInterpreter();
      final lines = interpreter.run(ast);
      execOut = lines.isEmpty ? '(no output)' : lines.join('\n');
    } on LexicalError catch (e) {
      err = e.toString();
    } on ParseError catch (e) {
      err = e.toString();
    } on SemanticError catch (e) {
      err = e.toString();
    }

    setState(() {
      _tokensText = tokensOut;
      _astText = astOut;
      _outputText = execOut;
      _errorText = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('SchedFlow Language'),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Load example program',
              icon: const Icon(Icons.playlist_play_rounded),
              onSelected: (key) {
                _controller.text = _presets[key]!;
                _runCode();
              },
              itemBuilder: (context) => [
                for (final key in _presets.keys)
                  PopupMenuItem(value: key, child: Text(key)),
              ],
            ),
            FilledButton.icon(
              onPressed: _runCode,
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: const Text('Run'),
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  controller: _controller,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'SchedFlow Source Code (.sf)',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
              ),
            ),
            if (_errorText != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorText!,
                  style: TextStyle(
                    color: scheme.onErrorContainer,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const TabBar(
              tabs: [
                Tab(text: 'Output'),
                Tab(text: 'Tokens (Lexer)'),
                Tab(text: 'AST (Parser)'),
              ],
            ),
            Expanded(
              flex: 4,
              child: TabBarView(
                children: [
                  _ConsoleView(text: _outputText),
                  _ConsoleView(text: _tokensText),
                  _ConsoleView(text: _astText),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsoleView extends StatelessWidget {
  const _ConsoleView({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: SelectableText(
        text.isEmpty ? '(empty)' : text,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
      ),
    );
  }
}

