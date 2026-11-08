# Recorded Source responses

Real responses saved by `scripts/capture-fixtures.sh`, which the owner runs on the Mac (the coding agent's network can't reach the job boards). Tests read them by path through the fake transport. Re-run the script to refresh them; tests should keep passing on any fresh capture.

| File | Source |
|---|---|
| `greenhouse-canonical.json` | `https://boards-api.greenhouse.io/v1/boards/canonical/jobs` |
