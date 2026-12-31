---
name: test-driven-development
description: Use when building features or fixing bugs test-first, when the user mentions red-green-refactor or asks for tests before code, when writing integration tests through public interfaces, when deciding which seams to test or what to mock, or when existing tests break on every refactor. Covers the red → green loop in vertical slices, running 1 test at a time (pytest/jest/vitest/cargo test/go test), with examples in tests.md/mocking.md.
---

# Test-Driven Development

TDD is the red → green loop; this skill makes it produce tests worth
keeping: what a good test is, where tests go, the anti-patterns, and
the rules of the loop. Consult every section before and during each
cycle, not after. Read `GLOSSARY.md` (if present) so test names match
the project's domain language; respect ADRs in the area you touch.

## When to use

- User wants a feature or bug fix built test-first, or says "TDD".
- User mentions `red-green-refactor` or asks for tests before the code exists.
- Deciding where tests go: which public interfaces (seams) get tests.
- Deciding what to mock — APIs, databases, time ([mocking.md](mocking.md)).
- Writing integration tests through real interfaces ([tests.md](tests.md)).
- Existing tests break on every refactor though behavior is unchanged.
- Suite green but the feature is broken (mock drift).
- About to write many tests for an unbuilt feature (horizontal slicing).

## Principles

- **Test through public interfaces, not implementation details.** A
  seam is the public boundary where you observe behavior without
  reaching inside; code can change entirely, tests shouldn't.
- **Test only at pre-agreed seams.** Write them down, confirm them
  with the user; no test at an unconfirmed seam. Agreement up front
  lands effort on critical paths and complex logic, not every edge.
- **Work in vertical slices.** One test → one implementation →
  repeat; each test a tracer bullet responding to what the last
  cycle taught. Bulk tests written first verify imagined behavior.
- **Red before green.** Failing test first, then only enough code
  to pass it — no anticipated tests, no speculative features.
- **Independent sources of truth.** Expected values: a known-good
  literal, worked example, or the spec — never recomputed the way
  the code does. Mock behavior: a recorded response, docs, or a
  contract test; mocks at system boundaries only (`mocking.md`).
- **Refactoring is not part of the loop.** It belongs to the review
  stage after green, with the passing suite as the safety net.
- **Interface shape in question?** Settle depth, seam placement,
  and exposure with the user before writing tests against it.

## Checklist

### 1. Agree the seams

Write down each proposed seam with a one-line note on what it
catches and what it misses; confirm the list with the user.

```
seam: Cart.checkout()  catches: totals, payment refusal  misses: shipping
seam: OrderRepo.add()  catches: persistence              misses: validation
```

### 2. Write one failing test at the seam

Name it for the behavior it specifies, not the method it calls
(`user_can_checkout`, not `checkout_calls_payment_service`).

```
"user can checkout with valid cart"   jest / vitest
TestUserCanCheckoutWithValidCart      go test
user_can_checkout_with_valid_cart     pytest / cargo test
```

### 3. Confirm red — for the right reason

Run only the new test: it must run (not "no tests matched") and
fail on the assertion, not on setup or a harness error.

```
pytest -x -k user_can_checkout            # or tests/test_cart.py::test_name
npm t -- -t "user can checkout"           # jest / vitest
cargo test user_can_checkout              # substring match on test name
go test -run TestUserCanCheckout ./...
```

### 4. Write the minimal code to pass

Only enough for this test. If that is a hardcoded literal, leave it or
triangulate: a second test with different inputs forces the general solution.

```
expect(add(2, 3)).toBe(5)     # minimal: return 5 passes
expect(add(4, 6)).toBe(10)    # second case forces real addition
```

### 5. Confirm green

Re-run the single test, then the suite; check the count, not just exit status.

```
pytest        npm t        cargo test        go test ./...
```

### 6. Keep the loop fast

Prefer watch mode (`ptw`, `jest --watch`) to full-suite runs every cycle.

```
ptw -- -x -k <name>         # pytest-watcher; pytest-watch: ptw -x -k <name>
npx jest --watch            # or: npx vitest (watch is the default)
cargo watch -x test         # or: bacon test
gotestsum --watch ./...     # go
```

### 7. Repeat per slice — and stop digging when stuck

One seam, one test, one minimal implementation per cycle — a tracer
bullet, not a plan written in advance (`tests.md`). Stuck after a few
attempts? Revert to last green, re-derive the value, go smaller.

```
git restore <files>    # back to the last green state
git stash              # or park the attempt entirely
```

## Common failure modes

| Symptom | What's happening | Correction |
|---|---|---|
| Test breaks after a refactor, behavior unchanged | Implementation-coupled: mocks internal collaborators, tests private methods, or verifies through a side channel (`db.query` instead of the interface) | Test through the public seam (`Cart.checkout()`); delete assertions on internals |
| Test can never fail | Tautological: the assertion recomputes the expected value the way the code does (`expect(add(a, b)).toBe(a + b)`) — or asserts nothing at all | Expected value from an independent source: a literal, worked example, or the spec — every test needs an assertion that can fail |
| Every test hand-builds the same multi-field object; the arrange phase drowns the assertion | Fixture duplication: setup noise hides what the test specifies | Test data builder with valid defaults; override only what the test cares about (`tests.md`) |
| Suite green, feature broken | Mock drift: a boundary mock returns, raises, or writes something the real dependency never would | Take mock behavior from a recorded response, docs, or a contract test (`mocking.md`) |
| Many tests written first, then all implementation | Horizontal slicing: bulk tests verify imagined behavior and the shape of things | Vertical slices: one test → one implementation → repeat |
| Runner reports `no tests ran` / `0 tests`, you proceed anyway | Vacuous green: the `-k` / `-t` / `-run` filter matched nothing | Check the reported count; fix the filter; never rely on `--passWithNoTests` |
| Red fails in setup (`TypeError`), not on the assertion | Red for the wrong reason: a harness bug, not missing behavior | Fix the test until the failure is the assertion itself |
| Test passes on retry, fails intermittently | Flaky: `sleep()`, wall-clock time, unseeded randomness, ordering, shared state | Inject a clock, seed randomness, poll — never `sleep()`; fix before continuing |
| Green won't come after several attempts | Step too big, or the expected value is wrong | Revert to last green (`git restore`), re-derive the value, take a smaller step |
| Mock asserted on call counts or order of an internal collaborator | Over-mocking: interaction testing inside your own code | Mock at system boundaries only; verify state through the seam (`mocking.md`) |

## Done when

- Every test seen red first, then green: `pytest -x -k <n>`,
  `npm t -- -t <n>`, `cargo test <n>`, `go test -run <n>`
- The `seam:` list confirmed by the user before the first test
  (step 1's `catches:` / `misses:` notes)
- Full suite green with the expected test count (`pytest`, `npm t`,
  `cargo test`, `go test ./...`)
- No test reaches past the seam: no `private` calls, no mock
  call-count assertions, no side-channel `db.query`
- No expected value is recomputed the way `add(a, b)` computes it —
  all come from an independent source of truth
- No `sleep()`, `Date.now()`, unseeded randomness, or order dependence
- `tests.md` / `mocking.md` consulted; `GLOSSARY.md` / ADRs respected
