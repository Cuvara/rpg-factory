# context-usage fixtures

Synthetic transcripts for `scripts/lib/context_usage.py` and the `factory-pipeline.py` verbs `context`, `status`,
`orca-wait` and `cost`. Every id is invented and every message text is the placeholder `SECRET-FIXTURE-TEXT
placeholder`: no output of the module or the verbs may contain `SECRET-FIXTURE-TEXT`.

## Layout

```
claude/                      fake Claude config dir (CLAUDE_CONFIG_DIR)
  projects/C--rpgf-fixture-demo-project/
    11111111-1111-4111-8111-111111111111.jsonl                      older session (opus)
    22222222-2222-4222-8222-222222222222.jsonl                      newer session (sonnet + haiku)
    22222222-2222-4222-8222-222222222222/subagents/agent-fixture01.jsonl   subagent (haiku, sidechain)
codex/                       fake Codex home (CODEX_HOME)
  sessions/2026/11/30/
    rollout-2026-11-30T10-00-00-0000fixt-0000-4000-8000-000000000001.jsonl   cwd matches (model a, then b)
    rollout-2026-11-30T09-00-00-0000fixt-0000-4000-8000-000000000002.jsonl   other cwd: never matched
unrecognised.jsonl           JSONL that is neither format (format not recognised)
```

## Placeholder cwd

Tests pass the cwd explicitly: `--cwd C:/rpgf-fixture/demo-project` (forward slashes, drive form, exactly this
spelling). A drive path counts as absolute on every OS (`_absolute()`), so it encodes to the same project directory
name `C--rpgf-fixture-demo-project` on Linux and Windows; Git Bash does not rewrite a `C:/...` argument. Do not use
`/c/...` (only Windows maps it to the drive) or a real directory. The matching Codex rollout records the cwd as
`c:\RPGF-Fixture\demo-project`, which canon-matches it (case and slashes differ on purpose).

## How tests must set it up

1. Copy the whole directory into a temp dir (never write into `tests/`), for example
   `cp -R tests/fixtures/context-usage/. "$tmp/cu/"`.
2. Set `CLAUDE_CONFIG_DIR="$tmp/cu/claude"` and `CODEX_HOME="$tmp/cu/codex"` (never the real home).
3. Set mtimes explicitly; git does not keep them. The newer Claude session is
   `22222222-2222-4222-8222-222222222222.jsonl`: touch the older one first, then the newer one. `context` picks the
   newest of the newest top-level Claude transcript and the newest matching Codex rollout, so touch last whichever
   should win:
   - Claude wins: touch the Codex rollout, then the 2222... session -> `context` = the newer Claude session.
   - Codex wins: touch the 2222... session, then the rollout `...000000000001.jsonl` -> `context` = the rollout.
   Use `touch -d` with distinct times (or a short wait) so the order does not depend on filesystem resolution.

## Expected numbers

`last_context(path)` (context of the last turn):

| transcript | tokens | source | model |
|---|---|---|---|
| 1111... (older) | 1305 = 5 + 1200 + 100 | claude | claude-opus-5-5 |
| 2222... (newer) | 26502 = 2 + 25000 + 1500 | claude | claude-sonnet-5-5 |
| subagents/agent-fixture01 | 1104 = 4 + 800 + 300 | claude | claude-haiku-5-5 |
| rollout ...0001 | 2100 = 2000 + 100 | codex | gpt-fixture-b |
| unrecognised.jsonl | None | None | None |

Notes: the newer session ends with a `<synthetic>` API-error assistant line (usage 0) and a user line; both are
skipped, so the context is the last real assistant message. The subagent file holds only sidechain records, which
count when a file has no main-chain record. The rollout's last token_count has `last_token_usage`
input 2000 (cached 1400 is inside it) + cache_write 100.

`context(cwd='C:/rpgf-fixture/demo-project')`: 26502 claude-sonnet-5-5 when the Claude session is newest, 2100
gpt-fixture-b when the rollout is newest. `context(cwd='C:/rpgf-fixture/nothing-here')`: tokens None, why
`no transcript for ...`. `context(transcript=<unrecognised.jsonl>)`: tokens None, why `format not recognised: ...`.

`claude_transcripts(cwd)` returns all three Claude files (subagent included); `codex_rollouts(cwd)` returns only
rollout `...0001`.

`usage(path)` (`{model: {in, cached, write, out}}`):

| transcript | model | in | cached | write | out |
|---|---|---|---|---|---|
| 1111... | claude-opus-5-5 | 15 | 2200 | 300 | 80 |
| 2222... | claude-sonnet-5-5 | 5 | 45000 | 6500 | 1000 |
| 2222... | claude-haiku-5-5 | 7 | 100 | 0 | 9 |
| subagents/agent-fixture01 | claude-haiku-5-5 | 4 | 800 | 300 | 60 |
| rollout ...0001 | gpt-fixture-a | 1600 | 900 | 0 | 150 |
| rollout ...0001 | gpt-fixture-b | 600 | 1400 | 100 | 80 |
| unrecognised.jsonl | (empty) | | | | |

Notes: in 2222..., `msg_fixture_new_1` spans three lines and `msg_fixture_new_3` two lines (same message.id, counted
once); the haiku message has no message.id and spans two lines with `requestId` `req_fixture_new_2` (counted once);
one line is truncated JSON and is skipped. In the rollout, the first token_count has `info: null` (skipped), the
second token_count is repeated (zero delta), one line is not JSON, and the first usage has no
`cache_write_input_tokens` (counted as 0); the model changes from gpt-fixture-a to gpt-fixture-b before the last
event.

Sum over every transcript of the cwd (all three Claude files and rollout ...0001):

| model | in | cached | write | out |
|---|---|---|---|---|
| claude-opus-5-5 | 15 | 2200 | 300 | 80 |
| claude-sonnet-5-5 | 5 | 45000 | 6500 | 1000 |
| claude-haiku-5-5 | 11 | 900 | 300 | 69 |
| gpt-fixture-a | 1600 | 900 | 0 | 150 |
| gpt-fixture-b | 600 | 1400 | 100 | 80 |

`usd` / `weighted` on the claude-sonnet-5-5 row of 2222... (`{in 5, cached 45000, write 6500, out 1000}`):

- `usd(row, {in 3, cached 0.3, write 3.75, out 15})` = 0.05289
- `usd(row, {in 3, cached 0.3, out 15})` = 0.048015 (no write price: write at the in rate)
- `weighted(row, {in 1, cached 0.1, write 1.25, out 5})` = 17630.0
- `weighted(gpt-fixture-a row, same weights)` = 2440.0
