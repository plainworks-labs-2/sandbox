# sandbox

PUBLIC builder repo. It holds no source code of the project it tests —
only this workflow and three small scripts. The project itself lives in
a private repo that never moves and is never named in these files: its
name is stored as a secret (`SOURCE_REPO`), so GitHub masks it in logs.

How it works:

1. A dispatcher in the private repo (or a manual run) starts
   `run-tests.yml` here with one input: the full commit SHA to test.
2. Backend and frontend jobs check out that exact commit over SSH with
   a read-only deploy key registered on the private repo
   (secret `SOURCE_KEY` here).
3. Each suite is split into shards (default 3). Every shard runs on its
   own runner, in this organization's Actions pool, at the same time.
   Standard runners are free here because this repo is public.
4. A final `report` job posts one pass/fail per suite back to that
   commit in the private repo as the `org/backend-test` and
   `org/frontend-test` statuses. The private repo's deploy job never
   moves; it still runs in the private repo after a merge.

Keeping the public logs clean (this repo's logs ARE public):

- Test output is captured to a file on the runner and never printed.
  The public log shows only a one-line test-count summary per shard.
- On failure, the failing-test details are filed as an issue in the
  PRIVATE repo — readable only by its owner — never printed here.
- No artifacts are uploaded. No source, key, or token value is printed.
- The workflow is `workflow_dispatch` ONLY. Never add `pull_request`
  or `push` triggers — fork runs must never get near the secrets.

What remains visible to anyone, by design: this workflow and scripts,
the fact that runs happen, their timing, and per-shard test counts.

Secrets this repo needs (Settings → Secrets and variables → Actions):

| Secret | What it is |
| --- | --- |
| `SOURCE_REPO` | Owner/name of the private source repo. A secret (not a variable) so GitHub masks it in logs. |
| `SOURCE_KEY` | Private half of the SSH deploy key. The public half sits on the private repo → Settings → Deploy keys, read-only, and nowhere else. |
| `CI_POSTGRES_DB` / `CI_POSTGRES_USER` | Database name and user for the throwaway Postgres that lives for one job. Kept as secrets so no project-identifying word appears in these public files. |
| `CI_POSTGRES_PASSWORD` | A test-only password for that same throwaway Postgres. Any random value; it feeds both the database and the tests in the same run. |
| `REPORT_TOKEN` | Fine-grained token on the private repo ONLY, with **Statuses: Read and write** and **Issues: Read and write**. Used to post the final result back and to file failure details privately. |

Variables: none. Shard count is a workflow input (default 3).
