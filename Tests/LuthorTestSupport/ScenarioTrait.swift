import Testing

/// Says which scenario of which OpenSpec spec a test covers: `@Test("…", .scenario("repeating-tasks", "Skip"))`.
///
/// The trait changes nothing about how the test runs. `scripts/check-specs.mjs` (`make specs`) reads it from the
/// source, and fails when a scenario in `openspec/specs/` has no test or a test names a scenario that does not exist.
public struct ScenarioTrait: TestTrait, Sendable {
  public let capability: String
  public let name: String
}

extension Trait where Self == ScenarioTrait {
  /// The test covers the scenario `name` of the spec `capability` (the spec's folder name).
  public static func scenario(_ capability: String, _ name: String) -> Self {
    ScenarioTrait(capability: capability, name: name)
  }
}
