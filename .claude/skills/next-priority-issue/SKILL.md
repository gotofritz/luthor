---
name: next-priority-issue
description: Use when asked to pick the most important open Luthor issue and work on it, using the P1/P2/P3 labels.
---

# Work on the next priority issue (gotofritz/luthor)

1. List open issues. Pick by label: P1 first, then P2, then P3. Ignore Backlog and anything labelled ios. Among equal priority, prefer clear correctness or data-safety bugs.
2. **First stop: tell the user which issue you picked.** The moment you have picked, and before any other step (reading AGENTS.md or the plans, installing a toolchain, branching, running anything), send the user a message with the issue number, its title and why you chose it. Say which reading of the issue you are starting on. Do not list other issues as needing input; their open questions are settled by brainstorming when each one is worked.
3. Never reject an issue for missing details. Brainstorming the details with the user is part of the task: start on the most likely reading, say which one, and ask the open questions while working.
4. Read AGENTS.md and docs/plans/20261207_product_and_architecture.md.
5. Cut a new branch, named as `.agents/rules/common.md` says, from `origin/main` (fetch first). Write a failing test first, then fix.
6. Run tests, swift-format and SwiftLint before pushing (`make lint`, `make test`; file-length rules have failed CI before).
7. Open a PR that closes the issue. If only part is done, first create a follow-up issue linking back to the original, so the PR can still close the original.
8. Watch CI. If the macOS runner fails to start for lack of capacity, say so plainly and ask the user to re-run it.
