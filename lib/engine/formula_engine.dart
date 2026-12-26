/// Formula engine: a small, safe arithmetic expression language used by the
/// workshop calculation rules (recipes).
///
/// Supported syntax
///  * numbers: `12`, `12.5`, `12,5` is NOT accepted inside formulas (use `.`)
///  * variables: identifiers made of letters, digits and `_` (e.g. `W`, `H`,
///    `FR`, `sash_overlap`). Variables are case-sensitive.
///  * operators: `+ - * / %` , unary `-` / `+`, parentheses
///  * comparisons: `< <= > >= == !=` (result 1 or 0)
///  * logic: `&&`, `||`, `!` (non-zero = true)
///  * ternary: `cond ? a : b`
///  * functions: `min(a,b,...)`, `max(a,b,...)`, `abs(x)`, `round(x)`,
///    `round(x, decimals)`, `ceil(x)`, `floor(x)`, `sqrt(x)`, `if(c,a,b)`,
///    `clamp(x,lo,hi)`
///
/// The engine never guesses values: an unknown variable is an error, which
/// lets the calculation engine report missing manufacturer deductions.
library;

import 'dart:math' as math;

class FormulaException implements Exception {
  final String message;
  final int position;
  final String formula;
  FormulaException(this.message, this.formula, [this.position = -1]);
  @override
  String toString() =>
      position >= 0 ? '$message (pos $position) in "$formula"' : '$message in "$formula"';
}

/// Thrown when a formula references a variable with no value.
class MissingVariableException extends FormulaException {
  final String variable;
  MissingVariableException(this.variable, String formula)
      : super('Unknown or missing variable "$variable"', formula);
}

enum _T { num, ident, op, lparen, rparen, comma, question, colon, end }

class _Token {
  final _T type;
  final String text;
  final double value;
  final int pos;
  _Token(this.type, this.text, this.pos, [this.value = 0]);
  @override
  String toString() => '$type($text)';
}

List<_Token> _tokenize(String src) {
  final tokens = <_Token>[];
  var i = 0;
  bool isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
  bool isIdentStart(String c) {
    final u = c.codeUnitAt(0);
    return (u >= 65 && u <= 90) || (u >= 97 && u <= 122) || c == '_';
  }

  bool isIdentPart(String c) => isIdentStart(c) || isDigit(c);
  while (i < src.length) {
    final c = src[i];
    if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
      i++;
      continue;
    }
    if (isDigit(c) || (c == '.' && i + 1 < src.length && isDigit(src[i + 1]))) {
      final start = i;
      while (i < src.length && (isDigit(src[i]) || src[i] == '.')) {
        i++;
      }
      if (i < src.length && (src[i] == 'e' || src[i] == 'E')) {
        final save = i;
        i++;
        if (i < src.length && (src[i] == '+' || src[i] == '-')) i++;
        if (i < src.length && isDigit(src[i])) {
          while (i < src.length && isDigit(src[i])) {
            i++;
          }
        } else {
          i = save;
        }
      }
      final text = src.substring(start, i);
      final v = double.tryParse(text);
      if (v == null) throw FormulaException('Invalid number "$text"', src, start);
      tokens.add(_Token(_T.num, text, start, v));
      continue;
    }
    if (isIdentStart(c)) {
      final start = i;
      while (i < src.length && isIdentPart(src[i])) {
        i++;
      }
      tokens.add(_Token(_T.ident, src.substring(start, i), start));
      continue;
    }
    final two = i + 1 < src.length ? src.substring(i, i + 2) : '';
    if (const ['<=', '>=', '==', '!=', '&&', '||'].contains(two)) {
      tokens.add(_Token(_T.op, two, i));
      i += 2;
      continue;
    }
    switch (c) {
      case '+':
      case '-':
      case '*':
      case '/':
      case '%':
      case '<':
      case '>':
      case '!':
        tokens.add(_Token(_T.op, c, i));
        break;
      case '(':
        tokens.add(_Token(_T.lparen, c, i));
        break;
      case ')':
        tokens.add(_Token(_T.rparen, c, i));
        break;
      case ',':
        tokens.add(_Token(_T.comma, c, i));
        break;
      case '?':
        tokens.add(_Token(_T.question, c, i));
        break;
      case ':':
        tokens.add(_Token(_T.colon, c, i));
        break;
      default:
        throw FormulaException('Unexpected character "$c"', src, i);
    }
    i++;
  }
  tokens.add(_Token(_T.end, '', src.length));
  return tokens;
}

/// AST node.
abstract class FNode {
  double eval(Map<String, double> vars, String src);
  void collectVars(Set<String> out);
}

class _Num extends FNode {
  final double v;
  _Num(this.v);
  @override
  double eval(Map<String, double> vars, String src) => v;
  @override
  void collectVars(Set<String> out) {}
}

class _Var extends FNode {
  final String name;
  _Var(this.name);
  @override
  double eval(Map<String, double> vars, String src) {
    final v = vars[name];
    if (v == null) throw MissingVariableException(name, src);
    return v;
  }

  @override
  void collectVars(Set<String> out) => out.add(name);
}

class _Unary extends FNode {
  final String op;
  final FNode a;
  _Unary(this.op, this.a);
  @override
  double eval(Map<String, double> vars, String src) {
    final x = a.eval(vars, src);
    switch (op) {
      case '-':
        return -x;
      case '!':
        return x == 0 ? 1 : 0;
      default:
        return x;
    }
  }

  @override
  void collectVars(Set<String> out) => a.collectVars(out);
}

class _Binary extends FNode {
  final String op;
  final FNode a, b;
  _Binary(this.op, this.a, this.b);
  @override
  double eval(Map<String, double> vars, String src) {
    if (op == '&&') {
      return (a.eval(vars, src) != 0 && b.eval(vars, src) != 0) ? 1 : 0;
    }
    if (op == '||') {
      return (a.eval(vars, src) != 0 || b.eval(vars, src) != 0) ? 1 : 0;
    }
    final x = a.eval(vars, src);
    final y = b.eval(vars, src);
    switch (op) {
      case '+':
        return x + y;
      case '-':
        return x - y;
      case '*':
        return x * y;
      case '/':
        if (y == 0) throw FormulaException('Division by zero', src);
        return x / y;
      case '%':
        if (y == 0) throw FormulaException('Division by zero', src);
        return x % y;
      case '<':
        return x < y ? 1 : 0;
      case '<=':
        return x <= y ? 1 : 0;
      case '>':
        return x > y ? 1 : 0;
      case '>=':
        return x >= y ? 1 : 0;
      case '==':
        return (x - y).abs() < 1e-9 ? 1 : 0;
      case '!=':
        return (x - y).abs() >= 1e-9 ? 1 : 0;
    }
    throw FormulaException('Unknown operator $op', src);
  }

  @override
  void collectVars(Set<String> out) {
    a.collectVars(out);
    b.collectVars(out);
  }
}

class _Ternary extends FNode {
  final FNode c, a, b;
  _Ternary(this.c, this.a, this.b);
  @override
  double eval(Map<String, double> vars, String src) =>
      c.eval(vars, src) != 0 ? a.eval(vars, src) : b.eval(vars, src);
  @override
  void collectVars(Set<String> out) {
    c.collectVars(out);
    a.collectVars(out);
    b.collectVars(out);
  }
}

class _Call extends FNode {
  final String name;
  final List<FNode> args;
  _Call(this.name, this.args);

  @override
  double eval(Map<String, double> vars, String src) {
    if (name == 'if') {
      return args[0].eval(vars, src) != 0 ? args[1].eval(vars, src) : args[2].eval(vars, src);
    }
    final v = args.map((e) => e.eval(vars, src)).toList();
    switch (name) {
      case 'min':
        return v.reduce(math.min);
      case 'max':
        return v.reduce(math.max);
      case 'abs':
        return v[0].abs();
      case 'round':
        if (v.length == 2) {
          final f = math.pow(10, v[1].round()).toDouble();
          return (v[0] * f).roundToDouble() / f;
        }
        return v[0].roundToDouble();
      case 'ceil':
        return v[0].ceilToDouble();
      case 'floor':
        return v[0].floorToDouble();
      case 'sqrt':
        if (v[0] < 0) throw FormulaException('sqrt of negative number', src);
        return math.sqrt(v[0]);
      case 'clamp':
        return v[0].clamp(v[1], v[2]).toDouble();
    }
    throw FormulaException('Unknown function "$name"', src);
  }

  @override
  void collectVars(Set<String> out) {
    for (final a in args) {
      a.collectVars(out);
    }
  }
}

const Map<String, List<int>> _functionArity = {
  // name: [minArgs, maxArgs]  (-1 = unbounded)
  'min': [1, -1],
  'max': [1, -1],
  'abs': [1, 1],
  'round': [1, 2],
  'ceil': [1, 1],
  'floor': [1, 1],
  'sqrt': [1, 1],
  'if': [3, 3],
  'clamp': [3, 3],
};

class _Parser {
  final String src;
  final List<_Token> t;
  int p = 0;
  _Parser(this.src) : t = _tokenize(src);

  _Token get cur => t[p];
  _Token next() => t[p++];

  bool isOp(String s) => cur.type == _T.op && cur.text == s;

  FNode parse() {
    if (cur.type == _T.end) throw FormulaException('Empty formula', src, 0);
    final n = ternary();
    if (cur.type != _T.end) {
      throw FormulaException('Unexpected "${cur.text}"', src, cur.pos);
    }
    return n;
  }

  FNode ternary() {
    final c = or();
    if (cur.type == _T.question) {
      next();
      final a = ternary();
      if (cur.type != _T.colon) throw FormulaException('Expected ":"', src, cur.pos);
      next();
      final b = ternary();
      return _Ternary(c, a, b);
    }
    return c;
  }

  FNode or() {
    var n = and();
    while (isOp('||')) {
      next();
      n = _Binary('||', n, and());
    }
    return n;
  }

  FNode and() {
    var n = cmp();
    while (isOp('&&')) {
      next();
      n = _Binary('&&', n, cmp());
    }
    return n;
  }

  FNode cmp() {
    var n = add();
    while (cur.type == _T.op && const ['<', '<=', '>', '>=', '==', '!='].contains(cur.text)) {
      final op = next().text;
      n = _Binary(op, n, add());
    }
    return n;
  }

  FNode add() {
    var n = mul();
    while (isOp('+') || isOp('-')) {
      final op = next().text;
      n = _Binary(op, n, mul());
    }
    return n;
  }

  FNode mul() {
    var n = unary();
    while (isOp('*') || isOp('/') || isOp('%')) {
      final op = next().text;
      n = _Binary(op, n, unary());
    }
    return n;
  }

  FNode unary() {
    if (isOp('-') || isOp('+') || isOp('!')) {
      final op = next().text;
      return _Unary(op, unary());
    }
    return primary();
  }

  FNode primary() {
    final tok = cur;
    switch (tok.type) {
      case _T.num:
        next();
        return _Num(tok.value);
      case _T.ident:
        next();
        if (cur.type == _T.lparen) {
          final arity = _functionArity[tok.text];
          if (arity == null) {
            throw FormulaException('Unknown function "${tok.text}"', src, tok.pos);
          }
          next();
          final args = <FNode>[];
          if (cur.type != _T.rparen) {
            args.add(ternary());
            while (cur.type == _T.comma) {
              next();
              args.add(ternary());
            }
          }
          if (cur.type != _T.rparen) throw FormulaException('Expected ")"', src, cur.pos);
          next();
          if (args.length < arity[0] || (arity[1] >= 0 && args.length > arity[1])) {
            throw FormulaException(
                'Wrong number of arguments for ${tok.text}()', src, tok.pos);
          }
          return _Call(tok.text, args);
        }
        return _Var(tok.text);
      case _T.lparen:
        next();
        final n = ternary();
        if (cur.type != _T.rparen) throw FormulaException('Expected ")"', src, cur.pos);
        next();
        return n;
      default:
        throw FormulaException(
            tok.type == _T.end ? 'Unexpected end of formula' : 'Unexpected "${tok.text}"',
            src,
            tok.pos);
    }
  }
}

/// A compiled formula.
class Formula {
  final String source;
  final FNode _root;
  Formula._(this.source, this._root);

  static final Map<String, Formula> _cache = {};

  /// Parses [source]. Throws [FormulaException] on syntax errors.
  factory Formula.parse(String source) {
    final key = source.trim();
    final cached = _cache[key];
    if (cached != null) return cached;
    final f = Formula._(key, _Parser(key).parse());
    if (_cache.length > 2000) _cache.clear();
    _cache[key] = f;
    return f;
  }

  /// Variables referenced by this formula.
  Set<String> get variables {
    final s = <String>{};
    _root.collectVars(s);
    return s;
  }

  double evaluate(Map<String, double> vars) {
    final v = _root.eval(vars, source);
    if (v.isNaN || v.isInfinite) {
      throw FormulaException('Result is not a finite number', source);
    }
    return v;
  }
}

/// Result of validating a formula against a set of known variable names.
class FormulaValidation {
  final bool ok;
  final String? error;
  final Set<String> unknownVariables;
  const FormulaValidation(this.ok, this.error, this.unknownVariables);
}

class FormulaEngine {
  /// Evaluate [source] with [vars]. Throws [FormulaException].
  static double eval(String source, Map<String, double> vars) =>
      Formula.parse(source).evaluate(vars);

  /// Checks syntax and that every referenced variable is in [known].
  static FormulaValidation validate(String source, Iterable<String> known) {
    try {
      final f = Formula.parse(source);
      final unknown = f.variables.difference(known.toSet());
      if (unknown.isNotEmpty) {
        return FormulaValidation(false, 'Unknown variables: ${unknown.join(', ')}', unknown);
      }
      return const FormulaValidation(true, null, {});
    } on FormulaException catch (e) {
      return FormulaValidation(false, e.toString(), const {});
    }
  }

  static final RegExp identifierPattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
  static bool isValidIdentifier(String s) =>
      identifierPattern.hasMatch(s) && !_functionArity.containsKey(s);
}
