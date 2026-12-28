---
name: work
description: Take a Yakada change from request to a reviewed and merged pull request without stopping. Use when asked to build, fix, change, or refactor something in the app, or to run a task end to end. Not for questions, reviews, or changes the user wants left uncommitted.
---

You own the result until the pull request merges, or until it waits for the user with a stated reason.

## 1. Plan

1. State the goal and a check that proves it, such as "the new widget test passes and the screenshot shows the card".
2. Read the section of `docs/FEATURES.md` for the behaviour and of `docs/PLAN.md` for the code.
3. Run `git status`, `gh pr list` and `git worktree list`. Look for open work that touches the same files.
4. Choose the approach: the files to change, the order, and the tests. Go on without asking.
5. Branch from the latest `origin/main`: `git fetch origin && git switch --no-track -c <short-topic> origin/main`. Use a worktree if the checkout has changes that are not yours.

Build on another open branch only if you need its code. Then use that branch as the pull request base.

## 2. Build

| Task | Steps |
|---|---|
| Bug | Reproduce it with a failing test. Find the first wrong decision in the code and fix it there. Search for the same fault elsewhere. |
| Feature | Name the data shape first. Build from `lib/domain` to `lib/data` to `lib/features`, with a test at each layer that gains behaviour. |
| Refactor | Confirm that tests cover the behaviour, and add missing ones first. Keep behaviour the same. Delete the old path in the same change. |
| Slow screen | Measure first. Find which provider rebuilds too much. Report the number before and after. |
| Schema | Follow the `change-schema` skill. |
| Exercises or routines | Follow the `add-exercises` skill. |

- Make the smallest change that meets the goal. Remove a guess that did not help.
- Commit in small steps that each pass `tool/check.sh --fast` and the affected tests.
- Update `CHANGELOG.md` if users notice the change, and `docs/` if it now says something false.
- Put an unrelated problem in your report, not in this branch.

## 3. Prove

1. Run the check from step 1 on the real result. A clean compile is not proof.
2. For a UI change, draw the affected screens in both themes and look at them. The `verify` skill has the command.
3. Run the `challenge` skill if the change touches stored data, backups, the live workout, the rest timer, or more than about 200 lines. Otherwise read your whole diff once.

## 4. Review

Follow the `review-change` skill on the committed branch. Fix the findings, then go on.

## 5. Ship

1. Follow the `open-pr` skill.
2. Follow the `tend-pr` skill for failed checks and for the merge.
3. Report the pull request link, whether it merged, what you proved, and what nobody has tested. Name any choice the user may want to reverse.

## When to stop and ask

Decide for yourself if a later commit can undo the choice. Ask only about:

- a product choice that the docs and the code do not settle
- lost user data, a new permission, or a network call
- a merge that `tool/merge_pr.sh` refuses, a release, a force-push, or a deleted branch

If three fixes fail the same check, stop editing. Write down what they all assume, and test that.

## Several tasks at once

- Give each task its own branch, worktree, and pull request. Never let two agents edit one checkout.
- Run one test suite, Gradle build, or emulator at a time. This Mac has 8 GB of RAM and little free disk.
- Read-only agents may run in parallel.
- Check a subagent's diff yourself. Its report is not proof.
