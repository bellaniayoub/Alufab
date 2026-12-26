import 'package:alufab/engine/formula_engine.dart';
import 'package:alufab/engine/units.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FormulaEngine', () {
    test('evaluates arithmetic, precedence, unary operators and parentheses', () {
      expect(FormulaEngine.eval('2 + 3 * 4', {}), 14);
      expect(FormulaEngine.eval('(2 + 3) * 4', {}), 20);
      expect(FormulaEngine.eval('1200 - 2*50 + 8', {}), 1108);
      expect(FormulaEngine.eval('-5 + 12', {}), 7);
      expect(FormulaEngine.eval('10 % 3', {}), 1);
    });

    test('evaluates variables, comparisons, logic, ternary and functions', () {
      final vars = {'W': 1200.0, 'H': 2100.0, 'N': 2.0, 'GWMAX': 45.0};
      expect(FormulaEngine.eval('(W - 100) / N', vars), 550);
      expect(FormulaEngine.eval('if(H > 1600 || GWMAX > 40, 3, 2) * N', vars), 6);
      expect(FormulaEngine.eval('N > 1 ? 10 : 5', vars), 10);
      expect(FormulaEngine.eval('ceil(W / 700)', vars), 2);
      expect(FormulaEngine.eval('floor(H / 1000)', vars), 2);
      expect(FormulaEngine.eval('round(123.456, 2)', vars), 123.46);
      expect(FormulaEngine.eval('min(W, H, 800)', vars), 800);
      expect(FormulaEngine.eval('max(W, H)', vars), 2100);
      expect(FormulaEngine.eval('clamp(2500, 500, 2000)', vars), 2000);
      expect(FormulaEngine.eval('abs(-42.5)', vars), 42.5);
      expect(FormulaEngine.eval('sqrt(144)', vars), 12);
    });

    test('throws MissingVariableException for unknown variables', () {
      expect(
        () => FormulaEngine.eval('W - 2*FRW', {'W': 1200}),
        throwsA(isA<MissingVariableException>().having((e) => e.variable, 'variable', 'FRW')),
      );
    });

    test('throws FormulaException on division by zero and syntax errors', () {
      expect(() => FormulaEngine.eval('100 / 0', {}), throwsA(isA<FormulaException>()));
      expect(() => FormulaEngine.eval('100 + * 2', {}), throwsA(isA<FormulaException>()));
      expect(() => FormulaEngine.eval('', {}), throwsA(isA<FormulaException>()));
      expect(() => FormulaEngine.eval('sqrt(-4)', {}), throwsA(isA<FormulaException>()));
    });

    test('validates syntax and variable scope statically', () {
      final ok = FormulaEngine.validate('(W - 2*FRW) / N', ['W', 'FRW', 'N']);
      expect(ok.ok, isTrue);

      final badVar = FormulaEngine.validate('W - UNKNOWN', ['W']);
      expect(badVar.ok, isFalse);
      expect(badVar.unknownVariables, contains('UNKNOWN'));

      final badSyntax = FormulaEngine.validate('W + (10', ['W']);
      expect(badSyntax.ok, isFalse);
    });
  });

  group('Units & Number Parsing', () {
    test('unit conversions are exact', () {
      expect(Units.mmToM(1500), 1.5);
      expect(Units.mToMm(2.4), 2400);
      expect(Units.cmToMm(120), 1200);
      expect(Units.mmToCm(1250), 125);
      expect(Units.inchToMm(10), closeTo(254.0, 1e-9));
      expect(Units.mmToInch(254), closeTo(10.0, 1e-9));
      expect(Units.areaM2(1000, 2000), closeTo(2.0, 1e-9));
      expect(Units.perimeterM(1200, 1500), closeTo(5.4, 1e-9));
      expect(Units.profileWeight(2500, 1.2), closeTo(3.0, 1e-9));
    });

    test('parses French, English, spaced and Arabic-Indic numbers', () {
      expect(Units.parseNumber('1200'), 1200);
      expect(Units.parseNumber('1200,5'), 1200.5);
      expect(Units.parseNumber('1 200,75'), 1200.75);
      expect(Units.parseNumber('1,200.50'), 1200.5);
      expect(Units.parseNumber('١٢٠٠'), 1200);
      expect(Units.parseNumber('-12,5'), -12.5);
      expect(Units.parseNumber('abc'), isNull);
      expect(Units.parseNumber(''), isNull);
    });
  });
}
