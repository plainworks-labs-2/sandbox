# sandbox

PUBLIC runner repo. It holds no source code of the project it tests —
only two workflows and three small scripts. The project itself lives in
a private repo that never moves and is never named in these files: its
name is stored as a secret (`SOURCE_REPO`), so GitHub masks it in logs.

How the bridge works:

1. The private repo's dispatcher mints a short-lived **GitHub App**
   token scoped to this repo (contents: write) and sends a
   `repository_dispatch` event (`bridge-test`) carrying the commit SHA
   and the caller's run id. Nothing else can start a run here.
2. The `check` job in `run.yml` strictly validates the payload (repo
   matches the `SOURCE_REPO` secret, SHA is 40-hex, run id is
   digits/digits), masks the SHA and run id, mints an App token scoped
   to the source repo with **statuses: write only**, and posts a
   *pending* status for both suites on that commit.
3. The backend (3 shards, Maven + Postgres) and frontend (3 shards,
   Jest) jobs check out that exact commit over SSH with a read-only
   deploy key registered on the private repo. The key is an
   **environment secret** (`SOURCE_KEY` in the `build-host`
   environment), so only jobs that declare that environment can read
   it. The shard jobs hold **no write token** — they run the code, and
   nothing else.
4. A final `report` job mints fresh App tokens (statuses: write for the
   results, issues: write for failure details) and posts one final
   pass/fail per suite to the commit — contexts `org/backend-test` and
   `org/frontend-test`, descriptions tagged with the caller's run id,
   and **no target_url**, so the source commit never links back here.
   On failure it also files the details as an issue in the PRIVATE
   repo, readable only by its owner.
5. `tidy.yml` deletes each finished run (and its own earlier runs), so
   the Actions tab stays empty. Artifact & log retention for this repo
   is set to **1 day**, so anything left expires fast.
6. The private repo's deploy job never moves; it still runs in the
   private repo after a merge.

Keeping the public logs clean (this repo's logs ARE public):

- Test output is captured to a file on the runner and never printed.
  The public log shows only a one-line test-count summary per shard.
- The source repo's name, the commit SHA, and the caller's run id are
  masked (`***`) in every log line.
- No artifacts are uploaded. No source, key, or token value is printed.
- The workflow starts on `repository_dispatch` ONLY. Never add
  `pull_request`, `push`, or `workflow_dispatch` triggers — runs must
  only ever start from the App-token dispatch.

What remains visible to anyone, briefly: these workflow/script files,
the secret *names*, and a run's existence for the minute or two while
it runs (plus up to 1 day of log retention before it expires).

Secrets this repo needs (Settings → Secrets and variables → Actions):

| Secret | Where | What it is |
| --- | --- | --- |
| `SOURCE_REPO` | Repository secret | Owner/name of the private source repo. A secret (not a variable) so GitHub masks it in logs. |
| `SOURCE_KEY` | **Environment secret** in `build-host` | Private half of the SSH deploy key. The public half sits on the private repo → Settings → Deploy keys, read-only, and nowhere else. Only jobs declaring `environment: build-host` can read it. |
| `BRIDGE_APP_ID` | Repository secret | The bridge GitHub App's numeric id. The App is installed on the source repo (statuses + issues write) and on this repo (contents write, used by the source to dispatch). |
| `BRIDGE_APP_PRIVATE_KEY` | Repository secret | The App's private key (`.pem` contents). Used only to mint 1-hour, single-repo, single-permission tokens in the `check` and `report` jobs. |
| `CI_POSTGRES_DB` / `CI_POSTGRES_USER` | Repository secret | Database name and user for the throwaway Postgres that lives for one job. Kept as secrets so no project-identifying word appears in these public files. |
| `CI_POSTGRES_PASSWORD` | Repository secret | A test-only password for that same throwaway Postgres. Any random value; it feeds both the database and the tests in the same run. |

Variables: none.
