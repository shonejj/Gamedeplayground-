# 08 · Publish a new version

Only when the player says so.

1. Everything is saved and pushed, and the page **Actions → Checks** on GitHub is green for your last commit. From a shell:
   ```bash
   gh api "repos/shonejj/gamedeplayground-/actions/runs?branch=$(git branch --show-current)&per_page=2" --jq '.workflow_runs[] | "\(.name) \(.status) \(.conclusion) \(.head_sha[0:7])"'
   ```
2. Bring it into `main` without force:
   ```bash
   git fetch origin main
   git merge-base --is-ancestor origin/main HEAD && git push origin HEAD:refs/heads/main
   ```
   If the first command says no, run `git merge origin/main`, test again, push again.
3. Start the release. The number: only repairs → last digit up (0.4.1), new things → middle digit up (0.5.0):
   ```bash
   gh api -X POST repos/shonejj/gamedeplayground-/actions/workflows/release.yml/dispatches -f ref=main -f 'inputs[version]=0.5.0'
   ```
   It writes the version and the changelog, makes the tag, builds Windows, macOS, Linux, Android, iPhone and browser, and
   renews the website. About 25 minutes.
4. Check: `gh api repos/shonejj/gamedeplayground-/releases/latest --jq '.tag_name, (.assets[] | "\(.name) \(.size)")'` shows the new number and all files;
   `https://shonejj.github.io/Gamedeplayground-/play/` starts the new version.
5. `git fetch origin && git merge origin/main`: the release made a commit of its own.
6. Tell the player it is ready, in short words: what is new, what to look at, what is still open.
