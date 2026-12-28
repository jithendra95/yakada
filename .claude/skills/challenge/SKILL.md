---
name: challenge
description: Try to break a Yakada change before it ships, and keep only findings that a run proves. Use for a risky or large change, or when asked to challenge, stress test, or find the blind spots of a diff.
---

Find failures. Do not fix them during the review.

1. Write the intent of the change in two sentences.
2. Start one fresh agent in its own worktree at the branch head, so it does not share your assumptions. Commit first, because it cannot see uncommitted work. Give it the intent, the base branch, and the brief below. Do not give it your reasoning.
3. Rerun the command of each finding yourself. Drop a finding that you cannot reproduce.
4. Fix each real finding with a test that failed before the fix.
5. Report the findings, the dropped ones, and the risks that nobody could run.

## Brief for the agent

> Break this change. Read the diff against the base, then the code that depends on it. Prove each finding with a failing test or a command, and give its exact output. Run one test directory at a time. A worktree shares its git config and branches with the user's checkout. Never run `git config` or create a branch in it. Test git scripts in a separate clone in a scratch folder: start each such command with `cd <clone> || exit 1`, and wait for the clone before you use it. Leave out style and anything you did not run. Do not push. Commit and edit only in this worktree or your scratch clone. No findings is a valid result.

Add the rows that match the diff:

| Change | Try to break |
|---|---|
| `lib/data/db` | Upgrade from each older schema with real rows. Restore an older backup. |
| `lib/data/backup`, imports | Missing fields, a file cut short, the same file twice, a failure halfway. |
| Completed workouts | Edit and delete a set. Do totals, records, and history stay in step? |
| Live workout, rest timer | Kill and restart the app mid-workout. Send it to the background past zero. Cross midnight. |
| Units | Enter pounds, switch to kilograms, and switch back. |
| Widgets | Text scale 2, dark theme, reduced motion, an empty list, a very long name. |
| Providers | Does a keystroke or timer tick rebuild more than its own cell? |
