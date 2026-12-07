---
name: next-priority-issue
description: Use when asked to pick the most important open Luthor issue and work on it, using the P1/P2/P3 labels.
---

# Work on the next priority issue (gotofritz/luthor)

1. List open issues. Pick by label: P1 first, then P2, then P3. Ignore Backlog and anything labelled ios. Among equal priority, prefer clear correctness or data-safety bugs.
2. Skip issues too vague to act on (no description, contradictory expectations).
3. As soon as you have picked, tell the user which issue and why, and in the same message list every other open issue that needs more input from them and what is missing, so they can add it while you work.
4. Read AGENTS.md and docs/plans/20261207_product_and_architecture.md.
5. Cut a new feature/<short-name> branch from `origin/main` (fetch first). Write a failing test first, then fix.
6. Run tests, swift-format and SwiftLint before pushing (`make lint`, `make test`; file-length rules have failed CI before).
7. Open a PR that closes the issue. If only part is done, first create a follow-up issue linking back to the original, so the PR can still close the original.
8. Watch CI. If the macOS runner fails to start for lack of capacity, say so plainly and ask the user to re-run it.
