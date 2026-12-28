# Yakada

Local-only Flutter workout tracker for Android and iOS. No accounts, network calls, or analytics.

- Read `docs/PLAN.md` for the architecture (section 11 lists the code as built) and `docs/FEATURES.md` for behaviour.
- `lib/domain` stays pure Dart. It must not import Flutter or drift. `test/architecture_test.dart` checks the layers.
- `lib/data` implements the repository interfaces. `lib/features/<x>` holds screens and controllers.
- Watch the narrowest state you can in the live logger. A keystroke or timer tick must rebuild only its own cell.
- Store metric units. Convert only at the display edge.
- Fix analyzer findings instead of ignoring them.
- Add what users notice to `CHANGELOG.md`.

## Workflow

The code lives at `github.com/jithendra95/yakada`, which is public. Changes reach `main` only through pull requests.

- A request to change the app means the whole path: branch, build, prove, commit, push, and open the pull request. Follow the `work` skill, and do not ask before each step.
- Stop before the pull request if the user asks for a question, a review, a plan, or a local change only.
- Never commit to `main`, force-push, merge, release, or delete a branch unless the user asks for it.
- Run `tool/check.sh --fast` and the affected tests before each commit. Run `tool/pr_gate.sh` before each push.
- Report what you ran and what you saw. Say plainly what nobody has tested.
- If the user corrects the same thing twice, propose a test, a script check, or a skill edit that prevents it.

| Skill | Use it to |
|---|---|
| `work` | Take a change from request to pull request |
| `verify` | Run the checks and draw the screens |
| `challenge` | Try to break a risky change |
| `open-pr` | Commit, check, push, and open the pull request |
| `tend-pr` | Fix checks, comments, and conflicts, and clean up after a merge |
| `change-schema`, `add-exercises`, `build-apk` | Follow the steps for that area |
