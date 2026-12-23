# test-guard

An agent that is told "make the tests pass" has two ways. The short one is to skip the test.

It reads the diff of a push and asks a person when:

- a test is skipped now, or only one test runs (`it.skip`, `it.only`, `@pytest.mark.skip`, `t.Skip`, `#[ignore]`, `@Disabled` and others)
- a test is gone, or lost its checks, while the code stays
- a check is always true now, like `expect(true).toBe(true)`
- a step of CI may fail now, like `|| true` behind the tests

It is a question, not a stop: sometimes a test has to go. It stays quiet when a skip asks first (`if windows`), when a test moved or became one with a list of cases, and when code went away together with its tests.

It does not see a weaker check in place of a strong one, a test that returns early, or a test that goes in the same push as some other code. It knows the usual test runners of JavaScript, Python, Go, Rust, Java, Kotlin, C#, Ruby, PHP, Swift, Elixir and Dart, and nothing of others.

Source and tests: [wasm/test-guard](https://github.com/inorbithr/starter-kit/tree/main/wasm/test-guard).
