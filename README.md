# sandbox

Private runner repo. It holds no source code of the project it tests: only two workflows and three small
scripts. The project's repo is named only in the `SOURCE_REPO` secret.

How a run works:

1. The source repo's `Org tests` workflow mints a GitHub App token for this repo (contents: write) and sends a
   `repository_dispatch` (`bridge-test`) with the commit and its run id.
2. `check` validates the payload, masks the commit, run id and repo name, and posts *pending* for
   `org/backend-test` and `org/frontend-test` on that commit (App token, statuses: write).
3. Backend (3 shards, Maven + Postgres) and frontend (3 shards, Jest) jobs check out that commit with the
   read-only deploy key `SOURCE_KEY` (environment `build-host`). They hold no write token.
4. `report` posts each suite's result on the commit, and on failure files an issue in the source repo
   (App tokens: statuses: write, issues: write).
5. `tidy.yml` deletes successful runs; logs are kept for 1 day.

Secrets:

| Secret | Where | What |
| --- | --- | --- |
| `SOURCE_REPO` | repository | owner/name of the source repo |
| `BRIDGE_APP_ID`, `BRIDGE_APP_PRIVATE_KEY` | repository | the bridge App's id and private key |
| `SOURCE_KEY` | environment `build-host` | private half of the source repo's read-only deploy key |
| `CI_POSTGRES_DB`, `CI_POSTGRES_USER`, `CI_POSTGRES_PASSWORD` | environment `build-host` | throwaway test database settings |
