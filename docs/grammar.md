# SchedFlow Formal Grammar (EBNF)

SchedFlow uses a context-free, LL(1)-friendly grammar implemented via a **Recursive-Descent Parser** in Dart (`lib/schedflow/parser.dart`). It defines **15 production rules** (exceeding the minimum requirement of 8).

---

## Production Rules

```ebnf
<program>         ::= <newlines>? <statement-list> EOF

<statement-list>  ::= ( <statement> <newlines> )* <statement>?

<statement>       ::= <let-stmt>
                    | <class-stmt>
                    | <show-stmt>
                    | <timetable-stmt>
                    | <if-stmt>
                    | <repeat-stmt>
                    | <while-stmt>

<let-stmt>        ::= "LET" IDENTIFIER "=" <expression>

<class-stmt>      ::= "CLASS" <expression> "ROOM" <expression> "AT" <expression>

<show-stmt>       ::= "SHOW" <expression>

<timetable-stmt>  ::= "TIMETABLE"

<if-stmt>         ::= "IF" <expression> "THEN" <newlines>
                      <statement-list>
                      ( "ELSE" <newlines> <statement-list> )?
                      "END"

<repeat-stmt>     ::= "REPEAT" <expression> "DO" <newlines>
                      <statement-list>
                      "END"

<while-stmt>      ::= "WHILE" <expression> "DO" <newlines>
                      <statement-list>
                      "END"

<expression>      ::= <comparison>

<comparison>      ::= <additive> ( ( "==" | "!=" | "<" | "<=" | ">" | ">=" ) <additive> )?

<additive>        ::= <term> ( ( "+" | "-" ) <term> )*

<term>            ::= <factor> ( ( "*" | "/" ) <factor> )*

<factor>          ::= "-" <factor>
                    | NUMBER
                    | STRING
                    | IDENTIFIER
                    | "(" <expression> ")"
```

---

## Operator Precedence (Highest to Lowest)

| Precedence | Operators | Associativity | Dart Parser Method |
| :---: | :--- | :--- | :--- |
| 1 (Highest) | `( ... )`, Literals, Identifiers | — | `_parseFactor()` |
| 2 | Unary `-` | Right-to-left | `_parseFactor()` |
| 3 | `*`, `/` | Left-to-right | `_parseTerm()` |
| 4 | `+`, `-` | Left-to-right | `_parseAdditive()` |
| 5 (Lowest) | `==`, `!=`, `<`, `<=`, `>`, `>=` | Non-associative | `_parseComparison()` |

---

## Sample AST Output (`formatAst()`)

For:
```text
LET hour = 8 + 2
CLASS "ACS311" ROOM 5 AT hour
```

`SchedFlowParser` produces:
```text
Program
  Let(var=hour)
    BinaryOp(+)
      Number(8)
      Number(2)
  ClassSchedule
    course:
      String('ACS311')
    room:
      Number(5)
    at:
      Var(hour)
```

