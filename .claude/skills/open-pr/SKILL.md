---
name: open-pr
description: Commit, check, push, and open a GitHub pull request for Yakada. Use when a change is ready to ship or when asked to open, raise, or update a pull request.
---

1. Read `git status` and the full diff. Keep unrelated changes out. Stage files by name, not with `git add -A`.
2. Commit with a short imperative title, such as `Float the active workout above the tab bar`. Give the reason in the body if the title does not show it.
3. Run `tool/pr_gate.sh`. It checks the branch, unwanted files, keys, the changelog, and the schema and exercise versions, then runs `tool/check.sh`. Pass `--base <branch>` for a pull request on another branch.
4. Fix what it reports and commit again. For private content, rewrite the unpushed commit instead. Do not push past a failure. If the machine cannot finish the tests, say so in the pull request and leave the box empty.
5. Push: `git push -u origin HEAD`.
6. Write the body to a scratch file with the headings of `.github/pull_request_template.md`. Then run `gh pr create --base <base> --title "<title>" --body-file <file>`. The base is `main`, or the branch that this work builds on. If the branch already has a pull request, use `gh pr edit`.

## The body

- Say what changes for the user first, then why. Stay under 30 lines.
- Tick only boxes that you checked in this session. Remove a line that does not apply.
- State what nobody has tested, such as Kotlin code or a real phone. CI does not compile Android or iOS.
- For a UI change, describe what the screenshots show. `gh` cannot upload images, so offer the files to the user.

The repository is public. Write test fixtures by hand, never from a real export. Keep names, email addresses, local paths, keys, and real workout data out of commits, pull requests, and screenshots.
