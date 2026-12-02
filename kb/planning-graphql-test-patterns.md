# Planning GraphQL Test Patterns

Reusable guidance for `Unified.Planning`'s `PlanningGraphQLTests`. These are integration
tests: each model is imported from a `.upimz` snapshot and requests execute against an
in-process Planning model agent, not a mocked GraphQL stack.

The current project's `src/X_PlanningTests/PlanningGraphQLTests/README.md` is the detailed
guide. Check the current source, tests, and GraphQL schema when they differ from this KB.
The source for this page was the earlier
`C:\Source\Main\Psc\.github\instructions\planning-graphql-tests.instructions.md`, checked
against `C:\repos\Unified.Planning` during migration.

## Fixture and snapshot selection

| Test type | Pattern | Isolation and cost |
|---|---|---|
| Read-only queries using a shared snapshot | `[Collection(XxxCollection.Name)]`, pass `XxxFixture` to `PlanningGraphQLTestBase` | Collection classes share the fixture and model; tests within that collection run sequentially. |
| Mutations using a shared snapshot file | Implement `IClassFixture<XxxFixture>`, pass the fixture to the base, and do not add the shared `[Collection]` | A fixture and uniquely named model are shared within the class but isolated from other classes. Tests in the same class must not rely on mutation order. |
| Feature-specific co-located snapshot | Parameterless base constructor, `[SnapshotName(..., Location = SnapshotLocation.TestDirectory)]`, and `[CaptureTestLocation]` on the concrete class | The base lazily creates and owns its fixture per test instance; it is not the shared class fixture. Snapshot imports can therefore be more frequent. |

Never put mutation tests in a collection that shares the model with other test classes:
mutations can leak into their results. Importing snapshots is expensive, so group related
mutation tests in a class where practical, while keeping each test independent.
`xunit.runner.json` enables parallel execution across collections.

Shared snapshots are in `src/X_TestData/GraphQL/`, relative to the `Unified.Planning`
repository root. For a new shared snapshot, add its constant in `SnapshotConstants`, its
fixture in `SnapshotFixtures.cs`, and its collection in `SnapshotCollections.cs`.
For a narrow feature-specific test, put the snapshot next to the test source:

```csharp
[SnapshotName("MySpecialModel", Location = SnapshotLocation.TestDirectory)]
[CaptureTestLocation]
public sealed class MySpecialTests() : PlanningGraphQLTestBase()
{
}
```

`CaptureTestLocation` captures the source path at compile time. Put both attributes on the
concrete class; the fixture resolves `{sourceFileDirectory}\MySpecialModel.upimz`.

## GraphQL requests and assertions

Serialize the request and use GraphQL variables for dynamic input instead of interpolating
values into JSON or query strings. This avoids quoting and escaping errors.

```csharp
var response = await SendGraphQLAsync(JsonConvert.SerializeObject(new
{
    query = "mutation AddBound($input: BoundsConfigInput!) { bounds { add(input: $input) { id name } } }",
    variables = new { input = new { name = boundName } }
}));
AssertNoErrors(response);
```

Static requests can use raw string literals. Verify operation names, input types, and
nullability against the current GraphQL mutation/input type source before adding tests.
Existing bounds examples use `BoundsConfigInput` for add, `CaseBoundsVariablesInput` for
bulk update, and `CaseBoundsVariableInput` for item update.

Available helpers include:

- `AssertNoErrors(response)` and `AssertHasWarnings(response, minCount: 1)`.
- `GetDataArray(response, "data.bounds.items")`, which reports missing paths or non-arrays.
- `GraphQLAssert.JsonAreEqual`, `JsonAreEquivalent`, and `JsonAreEqualWithSubsetArrays`;
  choose the comparison semantics appropriate for the test.

For whole-response assertions, put a golden JSON file next to the test, add
`[CaptureTestLocation]`, and use `GetTestDirectory()` to read it. Review captured output
against the intended behavior before accepting it as the expected result.

## Global models and plant paths

Queries traverse `model`, while mutations do not:

```graphql
# Query
{ plants { items { name model { bounds { items { name } } } } } }

# Mutation, with variables
mutation($plantName: String!, $input: BoundsConfigInput!) {
  plants(name: $plantName) { bounds { add(input: $input) { id name } } }
}
```

For filtered queries, the response starts at `data.plants.items[0].model`; inspect the
actual response before choosing an assertion path. Global-model plant tests belong with
the corresponding `GlobalModel` tests rather than a separate `PlantModel` folder.

## Checklist

- Choose the fixture based on whether the test is read-only, mutating, or feature-specific.
- Avoid shared mutable model state between classes and order dependencies within a class.
- Verify snapshot location, GraphQL schema, data paths, and helper semantics in current code.
- Use variables for dynamic input and check GraphQL errors before asserting response data.
- For a golden file, inspect the expected output rather than blindly accepting a capture.
