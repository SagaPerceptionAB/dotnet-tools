# CLAUDE.md

testgen and systemmap, Saga Perception's open-source (MIT) .NET tools, and their four packages (`docs/adr/0010`). Everything a
person reads (docs, comments, messages, commit and pull request titles as "komponent: vad") is Swedish; identifiers and
machine-readable codes, JSON keys and flags are English (`docs/adr/0003`).

## Rules

- This is the only source of testgen and systemmap. `SagaPerceptionAB/corporate-tools` used to carry a copy that could publish
  `SagaPerception.TestGen.Cli`, `SagaPerception.SystemMap.Cli` and `SagaPerception.SystemMap.AspNetCore` to the same feed as
  1.0.0. Before a version here reaches 1.0.0, check the feed: `release.yml` pushes with `--skip-duplicate`, so a version that is
  already there is skipped without an error.
- Package ids are permanent once they reach nuget.org, and a GitHub package made public cannot be made private again: neither
  happens without the owner (`docs/adr/0010`).
- The tools know no particular library, template or company setup; a user's app is never changed beyond the test project,
  one line in the solution and package versions in `Directory.Packages.props` (`docs/adr/0008`, `0010`).
- No backwards compatibility while everything is a preview: names and formats change outright, without aliases or migration,
  until the first external user (`docs/adr/0003`).
- testgen reads the spec in the app's own process, so it stays on the `Microsoft.OpenApi` major that ASP.NET Core's
  `AddOpenApi()` requires (2.x for .NET 10); Dependabot ignores its majors for that reason (`docs/adr/0007`).
- The slow `testgen init` test uses a `ProjectReference` (`TESTGEN_LIBRARY_PROJECT`), never a local feed: a package with a fixed
  version stays in the NuGet cache and the next run would test old code (`docs/adr/0007`).

## CI

- `ci.yml` runs on every pull request (the repo is public, so it costs no minutes) and its `changes` job picks what the change
  affects; `ci klar` is the one result meant to be required. It also runs everything every Monday and on `workflow_dispatch`.
- Before pushing, the local gate is `eng/check.sh`, run by the pre-push hook. Turn the hook on once per clone:
  `git config core.hooksPath .githooks`. It tests the affected solutions and formats the ones whose C# changed, by the same
  rules as `changes`; the samples, the package smoke test, CodeQL, audit and Windows stay in CI. Docs alone run nothing.
  `eng/check.sh --all` runs everything it covers. Keep its rules in step with the `changes` job.

## Working agreement

- Ask the owner one question at a time, in the question dialog (AskUserQuestion), recommended option first, and send a push notification just before it. Ask only what is genuinely theirs to decide; pick the obvious default yourself and say so.
- Before a choice between designs, sound it out with the owner first: one recommendation with its reason, not a survey of options.
- A visual change goes, in this order: screenshots before and after, so the owner sees what moved → the owner's approval of them (a correction starts again at the screenshots) → a `/simplify` pass over the diff → the pull request. A change with nothing to see starts at `/simplify`.
- Commits are authored as the owner, `Imamyable <37723862+Imamyable@users.noreply.github.com>`, unsigned. A cloud container can reset `git config` on a restart: check `user.name` before every commit.
- No `Co-Authored-By`, no "Generated with", no mention of Claude or AI in commits, pull requests or GitHub comments.
- Claude commits and pushes one topic per branch (`<session branch>-<topic>`) and opens one pull request per topic; the owner reviews and merges. Never push to the default branch.
