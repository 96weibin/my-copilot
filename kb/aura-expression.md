# Aura Expression

## Scope and sources

This is a navigation and troubleshooting guide. The primary reference is
`C:\repos\Unified.AuraAum\src\AuraExpression\AspenUnified.AuraExpression.Calculator\AuraExpressionDoc.md`.
The code anchors and selected behavior were checked on 2026-12-02 against
`C:\repos\Unified.AuraAum\src`; paths below are relative to that directory unless
otherwise noted. Consult the reference document for its complete function examples,
and verify exact behavior against the target branch.

The separate workspace `D:\Source\Releases\Main\Psc\Aura` and its project KB are older.
Use them only as historical context, not as the authority for the reference checkout.
The source document itself can contain incomplete or outdated examples, so compare
the grammar, visitor, context and tests when exact behavior matters.

## Architecture and calculation

| Area | Entry points | Responsibility |
|---|---|---|
| Grammar | `AuraExpression\AspenUnified.AuraExpression.Calculator\AuraExpression.g4` | ANTLR parser rules, keywords, and expression forms. |
| Evaluator | `AuraTemplateCalculatorConfig.cs`, `AuraObjectCalculatorConfig.cs`, `AuraObjectCalculator.cs`, `Internals\AuraExpressionVisitor*.cs` | Parse template formulas and instance overrides, evaluate expressions and track dependencies. |
| Shared contract and values | `AuraExpression\AspenUnified.AuraExpression.Infrastructure\IAuraObjectCalculatorContext.cs`, `IAuraCalculator.cs`, `AuraValue.cs`, `AuraCalculatorLogRecord.cs` | Context operations, typed values, measures, dependencies and diagnostic codes. |
| Domain implementation | `AuraModel\AspenUnified.AuraModel.CalculatorContext\CalculatorContextBase.cs`; `AuraExpression\AspenUnified.AuraExpression.Functions\CalculatorVolumeFunctions.cs` | Context-backed model lookups and domain calculations, including VCF and units. |
| Hosts | `AuraModel\AspenUnified.AuraModel.ModelManager\Calculator\AuraCalculator.cs`; `Aum\MonitoringAgent\AspenUnified.AumModel.MonitoringManager\Calculator\AumCalculator.cs` | Aura and AUM both configure and consume the shared calculator. Check both when changing shared behavior. |
| UI | `AspenUnified.AuraServices\UI\aura-workspace\components\expression-editor\expression-editor.ts`, `expression-definition.ts`, generated `AuraExpression*.js` | Aura wrapper supplies the browser parser, error listener, and static completion definitions to the common editor. Contextual completions come from the consuming page/backend. |

`AuraTemplateCalculatorConfig` stores parsed formulas and their default order;
`AuraObjectCalculatorConfig` merges instance overrides. `RecalculateAttributes()` skips
overridden values, tracks local and external dependencies, and may recalculate and
reorder local attributes over multiple cycles. Dependencies are cleared each cycle
because dereferenced identifiers can change dynamically. The template default is 10
cycles; an object config without a template defaults to 4, and both are configurable.
Inspect `LogRecords` for errors such as `ErrorExpressionCircularityDetected`,
`ErrorExceededMaxCalculationCycles`, and `InvalidAttributeType`. The calculator also
handles measures when applying calculated values.

The server parser removes its default error listeners in `ParseExpression`; do not
assume that this method alone provides user-facing syntax diagnostics. UI parser
annotations and successful server-side evaluation are separate checks.

## Syntax and function map

The following are representative forms from the reference document and source, not a
guarantee of successful evaluation in every model. Refer to the grammar and visitor
for exact argument alternatives, defaults, object restrictions, and units. Selected
examples, including the four-argument `VCF` and `StrappingTable(...).Name`, were
checked against the reference checkout's generated UI parser.

Literals include quoted strings, numbers including scientific notation, and booleans.
Operators include arithmetic, comparisons, `&&`, `||`, and `!`. Plain names and
bracketed names resolve local attributes; bracket identifiers allow spaces.
Selectors can expose intrinsic object properties such as `Name`, `Abbr`, `Template`,
and `ObjectType`, or a referenced attribute where the grammar allows it.

| Need | Example | Notes |
|---|---|---|
| Local attribute | `[MeasuredVolume]`, `[$MeasuredVolume]` | A bracketed name is an attribute reference; `$` denotes attribute usage rather than a customizable name. |
| Dynamic attribute | `@"MeasuredVolume"`, `@([AttributeName])` | Dereference resolves the resulting string as an attribute; dependencies may change during recalculation. |
| Conditional | `IF([Measurement], [MeasuredMass], 0)` | The visitor evaluates only the selected branch. |
| Fallback | `IFERROR(expr1, expr2)` | Current visitor checks the current attribute's calculator log after evaluating the first expression, then removes that record before evaluating the fallback. It is not a general exception handler. |
| Other objects | `UnitOp("Tank01").[Pressure]`, `Stream("S1").SourceUnit().[Pressure]`, `Emitter("E1").[Emission]` | Resolution depends on object and case context. |
| Material and tag data | `Material("Material1").Property("Mass").DefaultValue`, `TagData("TagAlias001").Value` | Material properties and tag aliases have distinct lookup paths and diagnostics. |
| Tank table | `StrappingTable("Table001").STV([Gauge])`, `StrappingTable("Table001").Name` | The reference grammar and visitor support table `Name`, `STV`, and `FRA`; empty table selector uses the default table. |
| Aggregate | `AVG([Pressure], ObjectType()=="Storage")`, `SUM(1, 2, 3)` | Filtered aggregates also support `Template()` and optional conditions; `SUM` additionally has a scalar argument-list form. |
| Past and base values | `PreviousCaseValue([$MeasuredMass])`, `BaseModelValue()` | Empty arguments refer to the current attribute; previous case and base model are different contexts. |
| Volume correction | `VCF([Density], [Pressure], [Temperature], "C15")`, `VCF(Material("Material1"))`, `VCF()` | Four-argument and three-argument forms are supported, as are material and no-argument forms. Explicit operands still require material resolution. |

### Function families

- **Math and logic:** `IF`, `IFERROR`, `ABS`, `SQRT`, and scalar `SUM`; filtered
  `SUM`, `AVG`, `MIN`, `MAX`, `COUNT`, `RMS`, `STDDEV`, and `VAR` use an attribute
  identifier plus an `ObjectType()` or `Template()` filter, optionally with a
  condition. The reference document has examples of both filter kinds.
- **Flow and object relationships:** `SourceUnit()`, `DestinationUnit()`,
  `LinkedObject()`, `TotalInput`, `TotalOutput`, and the input/output mass and volume
  totals. For total input volume, the visitor defaults the optional reconciled-value
  flag to `true` and rejects flow objects; check the corresponding visitor before
  generalizing behavior to another function.
- **Members and weighting:** `SumOfMembers`, `WeightedAverage`, and
  `WeightedAvgOfMembers`; check the selected object's type and the relevant
  context method.
- **Material and volume:** `VCF`, `STV`, `FRA`, `CTSH`, `GOV`, `NSV`,
  `EffectiveDensity`, and conversion functions such as `DFROMMV`, `LVTOM`,
  `GVTOM`, `GVTOE`, `GMTOE`, `MTOLV`, and `MTOGV`. Several have empty,
  explicit-argument, or material-based alternatives; availability varies by function.
- **Case and model values:** `PreviousCaseValue` and `BaseModelValue`; the omitted
  attribute selects the current attribute. Resolution is performed through the
  calculator context.
- **Diagnostics and statistics:** `Status`, `AdjustmentPercent`,
  `ImbalancePercent`, and `RedundancyPercent` depend on the relevant domain context.
  See the reference document for illustrative forms and the implementation for
  actual input validation.

The grammar puts `*`, `/`, and `^` in the same multiplicative rule, with recursive
left association. Use parentheses rather than assuming a different power precedence.
`0/0` currently returns zero in `VisitMultiplicative_Expression`; it is not a useful
test that `IFERROR` takes its fallback branch.

### VCF and version differences

The reference checkout supports the optional fourth argument for both general and
`UnitOp` expressions, for example
`UnitOp("Tank01").VCF([Density],[Pressure],[Temperature],"F60")`. The visitor
validates `C15`, `F60`, or `C20` case-insensitively and reports
`UnknownBaseTemperature` for an invalid value; it passes the validated value to the
context overload. If omitted, the context reads the model's base-temperature
setting. Do not assume a string is accepted merely because the grammar parses it.

The older `D:` workspace lacks this alternative and overload, and also lacks
`StrappingTable(...).Name`. These are version differences, not restrictions of the
reference checkout.

The grammar orders the numeric VCF inputs as **density, pressure, temperature**, while
the current context contract takes **density, temperature, pressure, materialId**.
Check each boundary explicitly when adding or modifying arguments.

## Change checklist

1. Establish the target workspace/branch and compare its grammar, visitor, and context;
   preserve existing syntax alternatives and behavior.
2. Update the relevant grammar rule and labeled arguments, then the matching visitor.
   Update `IAuraObjectCalculatorContext` and its host implementation only if the
   operation needs them. Validate types, units, defaults, and argument order.
3. If syntax changes, regenerate browser parser artifacts from the same grammar rather
   than editing generated JavaScript. The reference document shows Java generation
   with `-Dlanguage=JavaScript -visitor` into a temporary directory, but its list of
   files to copy is empty; check the actual output rather than relying on that list.
   The reference UI package uses ANTLR `4.8.0` and
   its existing parser header says ANTLR 4.8. Its parser imports the generated listener
   and visitor. Include the artifacts emitted and imported by the chosen generation
   options; verify the generated imports.
4. Update user-facing labels, documentation, and snippets in
   `expression-definition.ts` where relevant. Check consumer-specific autocomplete
   and custom validation separately; a completion entry is not proof of grammar support.
5. Add focused evaluator/context tests for old and new forms, invalid inputs, units,
   and relevant dependency or override behavior. Check Aura and AUM consumers.
   Existing test entry points include
   `X_AuraTests\AuraModelUnitTests\CalculatorVolumeFunctionsTests.cs` and expression
   scenarios under `X_AuraTests\AuraReqnrollTests\Features\ExpressionCalculator`,
   including `VcfExpressions.feature`, `BasicExpressions.feature`, and
   `ExpressionErrors.feature`.
6. Exercise the actual browser lexer/parser and check both error counts and full token
   consumption. Then verify server evaluation and logs with the required model/case
   context. Parser success alone does not establish semantic validity.

## Troubleshooting

- **Editor accepts/rejects unexpectedly:** compare the reference checkout's `.g4`, generated UI
  lexer/parser and `expression-definition.ts`; inspect whether the page supplies a
  custom validator. An older section of the `D:` workspace flow page mentions
  `getFunctionsKeyWords()` arrays, but the current Aura wrapper uses
  `getExpressionDefinition()` and `EXPRESSIONS`.
- **Syntax succeeds but result is missing:** inspect `LogRecords`, current object and
  case, attribute name versus `$` usage, object type, material/tag/table availability,
  measure information, and overrides.
- **Values are stale or cycles are exceeded:** inspect the actual local and external
  dependency records, dynamic references, calculation order, cycle limit and host's
  dependency handling; a parser-only test does not cover recalculation.
- **A formula works in one checkout only:** diff grammar, generated UI artifacts,
  visitor, context contract, and host. Do not copy version-specific examples blindly.
