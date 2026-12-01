# rpg-factory

Shared artifact metadata, lifecycle transitions, trace requirements and signed approval rules are documented in
[docs/architecture/artifacts.md](docs/architecture/artifacts.md).

`rpg-factory` is a Claude Code plugin that organises development work across the UnityIndie RPG MMO workspace. Engineering work spans five product repos; Game Design artifacts live in the optional `game-authoring` repo:

## Installation

Add the marketplace once, then install the plugin and update it when a new version is available:

```text
/plugin marketplace add CuongDuyNguyen/rpg-factory
/plugin install rpg-factory@rpg-factory
/plugin marketplace update rpg-factory
/plugin update rpg-factory@rpg-factory
```

| Repo key | Directory | Contents |
|---|---|---|
| `server` | `rpg-mmo-server` | Go gateway, Nakama plugin, C# realtime game server, Shared.GameLogic, deploy |
| `client` | `IndieRPGMMOAdventure` | thin Unity 6 client |
| `netcode` | `Netcode` | `com.cuvara.netcode` package |
| `unitydots` | `UnityDots` | `com.cuvara.dots` package |
| `uitoolkit` | `UIToolkit` | `com.cuvara.uitoolkit` package |
| `authoring` | `game-authoring` (optional) | Game Design GDDs, feature specs and decisions |

You give Claude a development request. The plugin works out, from the live state of the workspace, the following:

- which repo, module and specialised skill owns the change
- what else must change with it: cross-repo contracts, dependents, the changelog, docs, generated files
- which checks must run, which require a human, and what counts as evidence
- when to stop: at tags, at shared infrastructure, and at the release actions of the lead

Version 1.10.1 (see `VERSION`). Tags and releases: without explicit release authorization from the user in the
current task, an agent stops at **READY_TO_TAG** and the maintainer tags; when the user explicitly authorizes the
release in that task, the agent performs the authorized merge, version, tag and release steps itself, within that
scope and after the release checks pass. The guard's tag/release advisories apply either way.

## Commands

## Production workflows

Use the domain lead skill to author one discipline's artifacts. The optional private `game-authoring` repository follows the authoring layout declared in `registry.json`; it is not created or published by this plugin. Without it, the lead returns the artifact content in its response.

- Game Design: “Draft a combat gameplay system and mark unapproved damage values as proposals.”
- UI/UX: “Create an inventory screen specification with states, accessibility, and testable acceptance criteria.”
- 2D Art: “Specify an inventory icon and record its verified runtime export.”
- 3D Art: “Write a hero prop model and material specification, then prepare its delivery record.”
- VFX: “Specify a combat impact effect with event trigger, timing, and platform budgets.”

For cross-domain work, create a workflow spec with target IDs, kinds, sources, and acceptance criteria, then run:

```bash
python3 -B scripts/factory-workflow.py plan workflow.json --authoring <authoring-repo>
python3 -B scripts/factory-workflow.py status workflow.json --authoring <authoring-repo>
python3 -B scripts/factory-workflow.py report workflow.json --authoring <authoring-repo>
```

Plans order work from registered handoff contracts. Artifacts move through draft, proposed, reviewed, approved, in-implementation, verified, and released states; rejected and blocked artifacts recover through a new draft. Reviews record independent human assessment. Binding approvals require a trusted registered signing key and remain `HUMAN_REQUIRED` until one exists. Validation outcomes are `PASS`, `FAIL`, `WARN`, `HUMAN_REQUIRED`, `NOT_AVAILABLE` and `BLOCKED`; reports preserve these results and identify stale upstream revisions.

Optional tools are detected without launching applications or making provider requests during validation:

| Tool | When available | When absent |
|---|---|---|
| Pillow | Optional 2D palette/image inspection | `NOT_AVAILABLE`; structural image checks continue |
| Blender | Optional 3D DCC scene statistics | `NOT_AVAILABLE`; standard glTF/GLB checks continue |
| Unity | Optional prefab inspection | `NOT_AVAILABLE`; visual/runtime review remains human |
| Figma | Format-checked UI references | `NOT_AVAILABLE`; visual review remains human |
| ffmpeg | Optional media conversion when a workflow requests it | No conversion is attempted; provide a supported source/export |
| game-art-mcp | Optional concept exploration provider | `NOT_AVAILABLE`; author concepts manually |
| ai-pixel-art-image-generation | Optional concept exploration provider | `NOT_AVAILABLE`; author concepts manually |
| comfy-mcp + ComfyUI | Asset generation runs (`asset-gen`) | the workflow is rendered only; generation `NOT_RUN` |

## Skill map

| Request | Lead |
|---|---|
| Game concepts, mechanics, specifications or design decisions | `game-design` |
| UI/UX production requirements, screens or handoffs | `ui-ux` |
| 2D art direction, concepts, asset specifications or runtime exports | `art-2d` |
| 3D art specifications or delivery records | `art-3d` |
| VFX direction, specifications, budgets or delivery records | `vfx` |
| AI image generation (concept, sprite, icon, UI part, texture, 3D reference) through ComfyUI | `asset-gen` |


| Command | What you get | Changes anything? |
|---|---|---|
| `/rpg-factory:status [--remote] [--json]` | pending cross-repo work with its owning skill (wire rollout stage, READY_TO_TAG packages, unpinned releases, package-CI pin drift), uncommitted work per repo, embedded clones, validation evidence (current vs STALE), fetch freshness; optional authoring domain lifecycle counts, stale upstreams, FAIL and HUMAN_REQUIRED gates | no |
| `/rpg-factory:route <repo> <path>... [--lead <skill>] [--json]` (or `--domain <id>` / `--kind <kind>`) | lead / co-leads / legs / follow-ups for those files, touched contracts, checks by tier, gates - and why each skill was or was not chosen | no |
| `/rpg-factory:check <repo> [<path>...] [--status] [--json]` | runs the fast checks and grades them; `--status` grades stored evidence against the current tree (STALE / NOT_RUN) without running anything | runs builds/tests (not with `--status`) |
| `/rpg-factory:doctor [--json]` | install state (what this session loads), registry validity, repos, state paths, tools, hooks, dev tools (MCP servers, plugins, binaries: OK / WARN / DOWN / MISSING with fallback; WARN = every probe found but one reports a caveat, for example Codex in-session subagents off or outside the model policy; skills missing a required tool) | no |
| `/rpg-factory:domain [<id>] [--json]` | every registry domain with its lead, repos and artifact counts; for one domain: artifact kinds, quality and human gates, handoffs, artifacts by status, stale upstreams, FAIL and HUMAN_REQUIRED artifacts, next steps | no |
| `/rpg-factory:workflow plan\|status\|dispatch\|report <spec>` | dependency-aware artifact workflow: plan, node states, a dispatch contract (printed only), report | no |
| `/rpg-factory:pipeline tier\|validate\|planner\|dispatch\|verdict\|gate\|cleanup [args]` | delivery pipeline: task tier, plan validation, worker dispatch, review/QA verdicts, the READY_FOR_PR gate and cleanup | `verdict` records a verdict |
| `/rpg-factory:ui <request>` | UI plan: intent, only the UI skills the request needs (in order), lead route, missing context, component choices | no |
| `/rpg-factory:ui-figma <figma url> <request>` | the UI plan for a Figma frame (import, analyze, validate, troubleshoot); asks for the URL or project when missing | no |
| `/rpg-factory:ui-components <request>` | component selection from the real com.cuvara.uitoolkit catalog and Unity built-ins: reuse > configure > compose > missing | no |
| `/rpg-factory:ui-screen <request>` | the UI plan for implementing or wiring a screen (including imported UXML) | no |
| `/rpg-factory:ui-review <request>` | the UI plan for a review, loading only the validation skills | no |
| `/rpg-factory:assetgen list\|show\|resolve\|lint\|review-cmd [args]` | asset-gen data (purposes, styles, ComfyUI templates; core and game layer), a resolved spec, data lint, the Codex review command (printed, never run) | no |
| `/rpg-factory:vfx-plan [--effect <id>] [--project <dir>] [--style <file>] <request>` | the VFX production plan: the five steps (style profile, textures, recipe, capture, record) with their state, what is missing, the lead and next steps; NOT_VFX for a gameplay request; see `docs/architecture/vfx-production.md` | no |
| `/rpg-factory:vfx-lint --style <profile> --recipe <file> [--inspect\|--stats\|--spec <file>]` | one recipe linted against the project's `vfx-style` profile: per-rule PASS/FAIL/WARN/NOT_AVAILABLE rows (timing, HDR intensity, palette, textures, shader, budgets, capture conditions, recipe hash, spec match); writes nothing, exit 1 on a FAIL, 3 on a missing input | no |

Every verb also runs from a shell (Codex, scripts, other agents) as `python3 -B <plugin root>/scripts/factory-cmd.py
<verb> <args>`; `factory-cmd.py help [--json]` (schema `rpg-factory.commands/1`) lists each verb with its arguments, an
example and both forms. `--json` output is for agents: `domain` emits `rpg-factory.domain/1`.

Engineering work itself starts with the `factory-core` skill (the model invokes it; `/rpg-factory:factory-core`
works too). The `ui*` commands only plan; the plan names the route and the UI skills to load
(`docs/architecture/ui-skills.md`). The `vfx-plan` and `vfx-lint` verbs cover the VFX production chain (style profile,
textures, recipe, capture, lint, human review, record; `docs/architecture/vfx-production.md`). Multi-step delivery in any other repository starts with the `delivery` skill
(next section); `factory-core` calls it for the same flow inside the workspace.

## Delivery in any project

The `delivery` skill (`skills/delivery/SKILL.md`, kind core like `factory-core`, never a lead) holds the generic
multi-step delivery policy: the two-level flow (run lead, task leads), agent routing and fallback, cross-model
review, child worktrees, session release, QA tiers and the plan / verdict / gate pipeline
(`skills/delivery/references/delivery.md`). Its description names no RPG repo, so it applies to any repository.
`scripts/factory-pipeline.py` runs without the RPG registry: it reads `skills/delivery/pipeline-defaults.json`. The installed
plugin always ships `registry.json`, so there `--registry none` (or `RPG_FACTORY_PIPELINE_REGISTRY=none`) selects the defaults;
the commands the script prints for a next session then carry `--registry none`.
`factory-core` calls `delivery` and keeps only the RPG specifics (`skills/factory-core/references/parallel-work.md`).

To use it outside the UnityIndie workspace, add one line to the global agent instructions:

- Claude Code, `~/.claude/CLAUDE.md`:

  ```
  For multi-step work in any repository, load the rpg-factory:delivery skill (two-level flow, cross-model review, QA tiers, plan/verdict/gate).
  ```

- Codex, `~/.codex/AGENTS.md` (name the file; the installed plugin root is the directory that holds `skills/`):

  ```
  For multi-step work in any repository, read <rpg-factory plugin root>/skills/delivery/SKILL.md (two-level flow, cross-model review, QA tiers, plan/verdict/gate).
  ```

Only the delivery policy is generic. The git and file guards, the registry routing and the human gates stay
RPG-only: they apply to the UnityIndie workspace repos and never to another project.

## Execution modes

`analyze`, `plan`, `implement`, `validate`, `review`, `resume`. factory-core picks the mode from the request
and declares it (`factory-context.sh --mode <m>`); the hooks then **flag** departures for the session: in
`analyze` / `plan` / `review` every file write and state-changing command gets a `high` advisory, `validate`
flags anything but `run-checks.py`. The hooks never block (advisory only since 1.0.3). Every mode except validate/resume still invokes the lead skill - a plan comes from the
lead's workflow. Switching (e.g. to `implement`) is only done when you ask for it.

### Plugin boundaries

| Use | For |
|---|---|
| `rpg-factory` | Engineering changes in the five product repos and native Game Design artifacts in `game-authoring` |
| `web-game-factory` | web game projects outside this workspace |

Game Design may draft and propose gameplay values; binding them requires verified approval (`phase-scope`).

## Architecture

```
                         Developer task
                               │
                               ▼
                  ┌──────────────────────────┐
                  │  factory-core (skill)    │  resume → scope → baseline → ROUTE → branch → plan → implement
                  │                          │  → obligations → VALIDATE (runner) → verify → review → report
                  └────────────┬─────────────┘
                               │ factory-context.sh + registry.json      factory-status.py (derived
                               │ (modules, contracts, routing: lead /     cross-repo state: rollout
                               │  co-leads / legs / follow-ups, checks,   stage, READY_TO_TAG, pins,
                               │  gates, facts)                           in-flight topic branches)
              ┌────────────────┴─────────────────┐
              ▼                                  ▼
     cross-repo drivers                     domain + repo leads
     game-design                            GDD, feature specs, design decisions
     ui-ux                                  UI flows and interface specifications
     art-2d                                 2D art direction, concepts, production specifications and runtime exports
     art-3d                                 3D art briefs and delivery manifests
     vfx                                    VFX specifications and delivery manifests
     asset-gen                              AI image generation runs (ComfyUI), reviewed, human-approved
     wire-contract  server → Netcode → client     server-realtime   (C# game server, SGL)
     pin-bump       released tag → client pins    server-services   (Go gateway, Nakama, Redis, migrations)
     measure        benchmarks / baselines        server-ops        (Docker, k8s/Agones, monitoring, CD)
                                                  unity-package     (Netcode, UnityDots, UIToolkit)
                                                  client-integration(VContainer, Nakama/session, HUD, build)
                                                        │ load when the work needs the technology
                                                  tech skills (never routed; routing line "tech")
                                                  dotnet-gameserver · go-backend · unity-client-tech
                                                  unity-dots · netcode-client
                                                  UI (paths-scoped, entry ui-orchestrator): ui-orchestrator
                                                  ui-component-selection · ui-figma-import
                                                  ui-toolkit-screen · ui-validation
                                                  asset generation (paths assetgen/): comfyui · comfy-desktop-setup
                                                  · asset-style
                                                  VFX Graph effects (paths *.vfxrecipe.json, Effects/): vfx-graph
              └────────────────┬─────────────────┘
                               ▼
         run-checks.py (fast / extended / external, graded states + evidence JSON)
                         → verify-a-result → /code-review → report

 delivery (skill, kind core): the generic two-level flow, cross-model review, QA tiers and plan/verdict/gate;
          factory-core calls it, and any other repository can load it alone (no registry needed)

 hooks: SessionStart  install-status.py (stale install warning)
        PreToolUse    git-guard.py (Bash, PowerShell) · file-guard.py (Write/Edit/MultiEdit/NotebookEdit/Read)
                      · factory_session.py --skill (records the mode; tech skill first: advisory or auto-corrected to factory-core)
 dev tools: registry dev_tools → lib/devtools.py → snapshot "Tools for this change" + doctor
```

## Skill map

| Typical task | Lead skill | Repos | Key validation |
|---|---|---|---|
| Game concepts, mechanics, progression, GDD, feature spec or design decision | `game-design` | optional `authoring` | `artifact-lint`, `artifact-trace`, human gates |
| UI flow or interface specification | `ui-ux` | optional `authoring` | `artifact-lint`, `artifact-trace` |
| 2D art direction, concepts, asset specifications or runtime exports | `art-2d` | optional `authoring` | `artifact-lint`, `artifact-trace`, `art2d-quality` |
| 3D art brief or asset manifest | `art-3d` | optional `authoring` | shared artifact checks, `asset-manifest` |
| VFX specification or asset manifest | `vfx` | optional `authoring` | shared artifact checks, `asset-manifest` |
| Generate an image asset with AI (purpose x style x ComfyUI template), review it and record a gen-run | `asset-gen` | optional `authoring` | `artifact-lint`, `artifact-trace`, `assetgen-quality`; Codex prompt and image review; `assetgen-approval` |
| Add a message or field to the wire protocol, change the protocol version, JoinToken claims, or the Redis `servers:id` hash | `wire-contract` | server → netcode → client | `generate.sh` (protoc 29.3), `wire-parity.sh`, TestDotnetInterop, Netcode headless tests, pin-bump |
| Move the client to Netcode/UnityDots/UIToolkit vX.Y.Z or to sgl-vX.Y.Z; bump the unity-build-workflows toolkit | `pin-bump` | client (upstream read-only) | `pin-plan.py`, `pin-status.py`, DOTS Sample byte diff, CI 02-package-pins |
| Benchmark, encoding sweep, re-baseline, multi-client check | `measure` | server + client tools | expected value, control, run id, attribution; `bench.sh` legs |
| New game-server system, tick knob, metric, snapshot/AOI change, Shared.GameLogic | `server-realtime` | server | `dotnet test` + `verify-test-counters.py`, Deploy passthrough tests, golden regen, AOT publish |
| Gateway, Nakama RPC, Redis store, persistence migration | `server-services` | server | Go vet/test/build, MigratorTests (copy match), Nakama plugin image |
| Dockerfile, compose, k8s/Agones manifest, monitoring, backups, CD | `server-ops` | server | `validate-manifests.py`, autoscaler test, `docker compose --env-file .env.example config` |
| Netcode transport/prediction, UnityDots runtime, UIToolkit screens/codegen | `unity-package` | package repos | `check_metas.py`, Netcode headless tests, UXML drift, `package-ready.py` |
| Client DI wiring, Nakama/session flow, HUD/UI, DotsViews, build scripts | `client-integration` | client | Unity Test Runner via Unity MCP, CI 01-ci |

**Tech skills** (`kind: tech`) hold how a technology works in this workspace: architecture that spans
several files, idioms the code uses, pitfalls with the file that proves them, single-test commands, and
which dev tools help. They own no module and are never lead, leg or follow-up. The snapshot lists them
as `tech` in the routing line when a skill in their `used_by` works on the change.

| Tech skill | Used by | Covers |
|---|---|---|
| `dotnet-gameserver` | server-realtime, wire-contract, measure | tick order and rates, ECS world locking, zero-alloc idioms and guards, SGL C# limits, Net layer, xUnit idioms and filters, NativeAOT |
| `go-backend` | server-services, wire-contract | module wiring without go.work, entry points, storage seams, test doubles, single Go tests, integration-test skips |
| `unity-client-tech` | client-integration, unity-package, pin-bump | Entities system install and world lifecycle, UniTask and main thread, VContainer, asmdef/test assemblies, domain reload, WebGL, single Unity tests |
| `unity-dots` | unity-package, client-integration, measure | ECS or classic C#, system group tree and bootstrap install, `SystemOrderVerifier`, the package ECB singleton, measured Schedule vs ScheduleParallel thresholds, archetype-stable spawning, sync points, allocators, ECS tests |
| `netcode-client` | unity-package, wire-contract, client-integration, measure | TCP gateway hop and KCP-only gameplay transport and their PlayerLoop pump, KcpCrypto vs the sealed session, codecs, snapshot interning and merge, interpolation clock, prediction and reconciliation, reconnect, current per-packet allocation pitfalls, speed presence, subscriber isolation, headless tests |
| `ui-orchestrator` | client-integration | entry for UI requests: runs the UI plan, asks for missing context, loads only the UI skills the plan lists |
| `ui-component-selection` | client-integration | catalog of the real com.cuvara.uitoolkit (at a ref) plus Unity built-ins; selection reuse > configure > compose > missing |
| `ui-figma-import` | client-integration | Figma frame to UI Toolkit through the official connector and com.cuvara.uitoolkit 0.8: preflight, env check, headless import, validator, diagnostics, profile, bridge, preset |
| `ui-toolkit-screen` | client-integration | screens and popups on com.cuvara.uitoolkit 0.8: ScreenCreator, presenters, registration, navigator, codegen, settings, dialogs, theme service |
| `ui-validation` | client-integration | UI review and evidence: references, bindings, lifecycle, theme, responsive, runtime, tests; the ui-review checklist |
| `comfy-desktop-setup` | asset-gen | setting up Comfy Desktop, the vendored 9router image node and comfy-mcp for Claude and Codex through `scripts/comfy-desktop-setup.py` (read-only `--check`, `--apply`), the human steps and the traps |
| `asset-style` | asset-gen | how a game project's asset-gen art style is created, versioned and tuned: `project.json` and game styles over core styles, structured style fields, anchors, rejections, drift and the style QA rows |
| `comfyui` | asset-gen, art-2d, art-3d, ui-ux, vfx | comfy-template format and game-layer precedence, comfy-mcp setup and tool sequence, the 9router image node's pitfalls, ComfyUI ports, adding a purpose, style or template |
| `vfx-graph` | unity-package, vfx | VFX Graph effects with com.cuvara.vfx in UnityVFX: the recipe (`cuvara.vfx-recipe/1`) and its ops, catalog and describe before writing, build and apply, `import-texture`, the agent-owned Sandbox (`Tools~/vfxcli.py`, unity-mcp-cli), deterministic capture with its contact sheet and `stats.json`, the VFX Graph review checklist; the production chain is in `docs/architecture/vfx-production.md` |

**Dev tools.** Every repo, cross-repo and tech skill has a `## Tools` section naming the registry
`dev_tools` it uses (Unity MCP, Go LSP, C# LSP, pg-aiguide, context-mode, codex, dotnet, go, protoc,
docker, comfy-mcp) and the step each one is for. The snapshot prints "Tools for this change" with each tool's state;
when a tool is not OK the skill uses the registered fallback. There is no C# language server configured
yet (known issue `no-csharp-lsp`); the Go one is the workspace `lsp` MCP server.

## How routing works

Each registry module lists its owning `skills`; each contract lists a `driver`. For the files a task
touches (`--paths`), `factory-context.sh` prints a **routing** block:

Domains group artifact kinds, leads, repositories, quality gates and handoffs. For intent without paths,
`--domain <id>` prints a domain entry point and `--kind <artifact-kind>` finds its claiming domain; when a
kind has multiple claims, choose with `--domain` or a validated `--lead`. Path routing keeps module ownership
precedence and reports the selected lead's domain as `routing.domain`; combining `--domain` with paths warns
when that route selects another domain. No keyword inference is used.

- **lead:** exactly one skill, chosen deterministically - a cross-repo contract driver first, then a
  repo-kind driver whose contract source changed, then the primary owner of a touched module, then a
  secondary owner; ties break on `skills.<name>.order` (wire-contract 10 … measure 80).
- **co-leads:** other lead candidates, run after the lead in that order (code → deploy → measurement).
- **legs:** same-repo skills the lead runs inside its workflow.
- **follow-ups:** work in other repos, reported for later (e.g. after a Shared.GameLogic change,
  `pin-bump` the client).
- **AMBIGUOUS:** printed only when the registry cannot decide; `--lead <skill>` overrides (validated,
  exit 2 when the skill is not a candidate). `--explain` shows why every skill was or was not chosen.

Files matching no module map to `<repo>.root` (repo-level files); `X.meta` routes like `X`; duplicate
module paths are rejected by `check-registry.sh`. The snapshot resolves the repo (or worktree) from
the current directory.

```bash
scripts/factory-context.sh --repo server --paths backend/shared/proto/wire.proto
# **Routing** lead `rpg-factory:wire-contract` · legs server-realtime, server-services · follow-ups pin-bump, unity-package
#   lead because: contract wire-generated (source touched); cross-repo dependent ... (class 0, order 10)
# Contract `wire-generated` (source touched, driver wire-contract): server:backend/shared/proto/gen/; ...; netcode:Runtime/Protocol/Generated/Wire.cs
# Gates for this change: **tag**
```

Tests: `tests/routing.test.sh` (task scenarios + 15 real historical commits replayed read-only) and
`tests/routing-properties.test.py` (the recent history of every repo: one lead per commit, lead set
independent of file order, no lead that is also a follow-up, full coverage).

## Contracts

| Contract | Source → copies | Driver |
|---|---|---|
| `wire-generated` | `wire.proto` → Go gen, C# gen, Netcode `Wire.cs` (byte copy) | wire-contract |
| `protocol-version` | C# `WireProtocol.ProtocolVersion` ↔ Go `WireProtocolVersion` ↔ Netcode `WireProtocolVersion.Current` (+ gateway flag) | wire-contract |
| `join-token` | gateway `transfer/join_token.go` ↔ `shared/jwt/` ↔ C# `JwtValidator.cs` | wire-contract |
| `redis-server-registry` | C# `RedisServerRegistry.cs` ↔ Go `redisstore/registry.go` | wire-contract |
| `nakama-rpc` | `nakama/main.go` + handlers ↔ gateway, game server and client callers | server-services |
| `sgl-pin` | Shared.GameLogic `package.json` (sgl-v tag) → client manifest + lock; package CI pins are watchers | pin-bump |
| `package-pins` | client manifest → lock + DOTS Sample; upstream package.json/tags | pin-bump |
| `gamestate-migrations` | `Persistence/Migrations/` → `deploy/db/migrations/gamestate/`, `init-gamestate.sql` | server-services |
| `server-knobs` | `ServerEnv.cs` → compose + Agones/k8s fleet env (co-edit clause for server-realtime) | server-realtime |
| `transport-security` | gateway/Nakama TLS + `GAMESERVER_SEALED` switches (`k8s/app/40-gateway.yaml`, fleets, compose) ↔ gateway TLS flags, `NakamaTlsPin.cs`, smoketest/verify pins, Netcode sealed client, client pin loading. Capabilities first, then the switch | server-ops |

Contract **watchers** are files that pin another repo without being a copy - the package CIs (Netcode CI
installs UnityDots at a tag, UnityDots CI installs Netcode and Shared.GameLogic at tags). `factory-status`
compares them with the client pin and the latest tag.

## Validation

`scripts/run-checks.py --repo <key> --paths <files>` resolves the registry checks for the touched
modules and their dependents, runs them, and grades each one. It runs in the worktree it is invoked from (git
toplevel of the cwd, or `--repo-path <dir>`; the canonical checkout only when the cwd is outside every worktree of the
repo, announced in the output), writes no `.pyc` (`PYTHONDONTWRITEBYTECODE=1`, `PYTHONPYCACHEPREFIX`), and adds a
`canonical-checkout-guard` FAIL row if anything changed in the canonical checkout during the run:

| State | Meaning |
|---|---|
| PASS | ran, exit 0, the parser found evidence (tests executed > 0, expected line), no files left behind |
| FAIL | failed; or exit 0 without evidence (0 tests, all skipped); or it polluted the product repo |
| BLOCKED | a `needs` prerequisite did not PASS in this run, or the check directory is missing |
| NOT_AVAILABLE | a required tool is missing on this machine |
| HUMAN_REQUIRED | extended check not approved (`--approve <id>`), or external (Unity Editor, CI, Docker stack, cluster) |
| SKIPPED | excluded on purpose (`--only`, `--tier`, `--dry-run`); a duplicate command is graded on the shared output |
| NOT_RUN | (`--status`) declared for the change, never executed |
| STALE | (`--status`) executed, but HEAD, the diff or untracked files in the check's directory, or the check definition changed since |

Parsers: `go-test`, `dotnet-test`, `exit`, `regex:<pattern>`. Every executed check is stored with the
identity of the tree it ran on and its full log under `~/.local/state/rpg-factory/evidence/`;
`--status` re-grades that evidence against the tree as it is now, without running anything. The report
template (`skills/factory-core/references/report.md`) takes the runner table verbatim and requires a
`--status` pass with nothing STALE.

Read-only check scripts against the product repos:

| Script | Purpose |
|---|---|
| `scripts/factory-status.py [--remote] [--strict]` | Derived cross-repo state: contract consistency, wire rollout stage, package release state (READY_TO_TAG), pins vs latest tags, package-CI pins (watchers), build-toolkit refs, uncommitted work, embedded clones, validation evidence (current/STALE), fetch freshness, in-flight topic branches, pending items with owning skill; optional authoring domain lifecycle counts, stale upstreams, FAIL and HUMAN_REQUIRED gates. Never fetches: remote conclusions are labelled with the last fetch's age (stale after 24 h, with the `git fetch` to run) |
| `scripts/checks/pin-status.py [--remote]` | For every client pin: manifest = lock, upstream tag exists, newer tags available, `.sample-source` |
| `scripts/checks/pin-plan.py <pkg> <tag> [--client-ref REF]` | Exact manifest/lock edits (lock hash = tag commit), dependency changes, DOTS Sample files |
| `scripts/checks/wire-parity.sh` | Netcode `Wire.cs` byte-identical to the server binding, and the protocol version equal in all three places |
| `scripts/checks/netcode-headless.sh` | Netcode headless tests from a temp copy (Netcode has no `.gitignore`), with .trx counters |
| `scripts/checks/package-ready.py <pkg-dir>` | "READY to tag vX.Y.Z", or the exact reasons it is not |
| `scripts/checks/unity-package-pins.py` | Local mirror of client CI 02-package-pins step 1 |

## Resuming interrupted work

There is no workflow database: state is derived from git each time (plus the check evidence, kept
outside the repos). `factory-status.py` answers "what is left" after a
crash, a failed leg or a new session - including uncommitted work and which validation is STALE - e.g. `server bindings ✓ · Netcode copy ✓ ·
Netcode release ✗ (READY_TO_TAG netcode v0.46.0) · client pin ✗`. Cross-repo tasks use one branch topic
in every repo (`feat/wire/party` in server, Netcode and client) so the legs are linked.

## Git safety and human gates

Three layers, all inside the workspace (plus `gh` commands naming a workspace repo, wherever they run). Since 1.0.3 the hooks are **advisory only**: they never ask you to confirm and never block the agent. A match is passed to the agent as context (`rpg-factory advisory (high|warn): ...`); `high` marks the former deny class, `warn` the former ask class.

1. **Rules** in `skills/factory-core/references/git-safety.md` (baseline preservation, explicit
   staging, `<type>/<area>/<topic>` branches, no tag without explicit release authorization).
2. **Guard** - `scripts/git-guard.py`, PreToolUse on **Bash and PowerShell**. It expands a command
   into what actually runs: wrappers (`env`, `sudo`, `timeout`, `nohup`, `nice`, `command`, `exec`,
   `xargs`, `find -exec`), nested shells (`bash -c`, `sh -c`, `eval`, `cmd /c`, `powershell -c`),
   repo git aliases, PowerShell quoting and the `&` call operator.
   - **Advisory `high`:** creating, deleting or pushing tags; tag/release creation through `gh` (REST
     `git/tags`, tag refs, `/releases`; GraphQL `createRef refs/tags/...`, `createRelease`;
     `gh release create/edit/upload`); repository deletion/archival (`gh repo delete/archive`,
     `DELETE repos/<o>/<r>`).
   - **Advisory `warn`:** every other GitHub mutation - `gh api` writes (method as gh decides it), GraphQL
     mutations or queries from a file, branch protection / rulesets, `gh repo edit/rename/sync`,
     secrets, variables, workflows, runs, PR/issue mutations. Read-only `gh` passes.
   - **Advisory `warn`:** destructive git (`reset --hard`, `clean -f`, `checkout --`, `restore`, `stash`,
     `branch -D/-f`, `checkout -B`, `switch -C`, `update-ref`, `gc --prune`, `reflog expire`), any
     `push`, `add -A`, `commit`/`merge`/`cherry-pick`/`revert`/`am`/`pull --rebase`/`reset <commit>`
     on protected branches (worktrees use their main checkout's list), `pull` without `--ff-only`,
     renaming/deleting a protected branch, `fetch` into local branches, `remote add/set-url/remove`,
     `config` writes to aliases / remote URLs / `insteadOf` / `hooksPath` / credential helpers,
     `symbolic-ref` writes, history rewrites, submodule updates/additions, git hidden behind an interpreter one-liner or `$VAR`/`$(...)` as the program, and every
     registry `human_gates[].match` (kubectl/helm/ssh, `gh workflow run`, `gh pr create/merge`,
     `.env`/`kubeconfig.local`, `toggle-packages.sh`, Docker stack lifecycle, backups, load runs,
     Unity batch builds, `schema_migrations` writes).
3. **File guard** - `scripts/file-guard.py`, PreToolUse on `Write|Edit|MultiEdit|NotebookEdit|Read`:
   writes into embedded clones, submodule content, registry generated paths or secrets get a `warn`
   advisory, as do secret reads; writes in a read-only mode get a `high` advisory. Nothing is blocked.
   Linked worktrees of a workspace repo (e.g. `.wt-client-cleanup/`) get that repo's rules; paths outside
   the workspace get no advisory, even with `RPG_FACTORY_WORKSPACE` set.

Every hook command ends with `; exit 0`: a missing or crashing hook script never returns Claude Code's
blocking exit code 2, and its stdout still reaches the session.

Where Factory keeps state (`scripts/lib/fstate.py`, always absolute, never inside a repo): per-session
scratch (the declared mode, the skills run) under `$TMPDIR/rpg-factory` if `$TMPDIR` is a usable absolute
directory, else `/tmp/rpg-factory`, else `<persistent>/tmp` (on Windows, Python 3.13+ does not treat `/tmp`
as absolute, so hooks there use `~/.local/state/rpg-factory/tmp` unless `TMPDIR` is a Windows path); check evidence under `$XDG_STATE_HOME/rpg-factory` (default `~/.local/state/rpg-factory`).
Releases up to 1.0.0 also kept a tripwire latch there (`latch/`, `audit/`, `activity/`); nothing reads
those directories any more, and they can be deleted.

Workspace model: the five **workspace repos** (registry), **git submodules** inside them (`com.gdk.*`,
`unity-build-workflows`: pointers are user state), **embedded clones** (gitignored
`IndieRPGMMOAdventure/Packages/com.cuvara.*`: user work in progress, never the canonical package checkout -
a snapshot run inside one says so), **git worktrees** (resolved from the cwd), and **external repos**
(e.g. `Cuvara/unity-build-workflows` itself: only its consumer side - submodule pointer and `@vN` refs -
is modelled).

The guard never approves anything and never crashes a session (errors mean "no opinion"); a broken
registry regex disables only that gate. `RPG_FACTORY_GUARD=off` turns the guard off for a session.

## Installation

```bash
# from GitHub
claude plugin marketplace add Cuvara/rpg-factory
claude plugin install rpg-factory@rpg-factory --scope user

# from a local clone
claude plugin marketplace add /mnt/c/Workspaces/UnityIndie/rpg-factory
claude plugin install rpg-factory@rpg-factory --scope user

# one session against the working tree, no install (development only)
claude --plugin-dir /mnt/c/Workspaces/UnityIndie/rpg-factory
```

### Updating - what a session actually loads

Observed with Claude Code 2.1.280 (`tests/dogfood.sh --installed` checks it on every release):

| Marketplace | Sessions load | New content reaches sessions | `claude plugin update` |
|---|---|---|---|
| **directory** (`marketplace add /path/to/rpg-factory`, this workspace) | the marketplace directory **in place** (`installLocation` in `known_marketplaces.json`); the cache copy under `~/.claude/plugins/cache/` is not what runs | at the next session start - including uncommitted edits in that checkout | refreshes the install **record** (`claude plugin list` version); a no-op while `plugin.json`'s version is unchanged |
| **GitHub** (`marketplace add Cuvara/rpg-factory`) - *not verified here* | expected: the version-keyed cache copy `~/.claude/plugins/cache/rpg-factory/rpg-factory/<version>/` | only after a version bump + update (or uninstall + install) and a restart | a no-op while the version is unchanged |

```bash
claude plugin marketplace update rpg-factory
claude plugin update rpg-factory@rpg-factory      # picks up a new version; restart Claude Code afterwards
# same version, new content (GitHub marketplace): reinstall
claude plugin uninstall rpg-factory@rpg-factory && claude plugin install rpg-factory@rpg-factory --scope user
```

**Hooks bind when a Claude Code session starts.** A session that was already running when rpg-factory was
installed or enabled has *no* Factory hooks - no guard, no file guard, no modes - and a
compaction (`/compact`, auto-compact) does not load them either. Start a new session (resuming with
`claude --resume` starts a new process and does load them). Check: in a protected session
`/rpg-factory:doctor` exists and reports the runtime; if the command is unknown, the plugin is not loaded in
this session. (Observed 2026-09-30: the session that built and tagged v0.4.0 had started before the first
install and ran with no Factory hooks; fresh, resumed and `--plugin-dir` sessions stopped the same tag.
Historical: that was the pre-1.0.3 guard, which still issued permission decisions; since 1.0.3 the hooks are
advisory only and a tag gets a `high` advisory, not a block.)

`python3 scripts/install-status.py` reports the mode, what the install loads, the session's
`CLAUDE_PLUGIN_ROOT`, and a state: `CURRENT`, `STALE` (record or copy older than the source),
`CONTENT_MISMATCH` (cache mode, same version, different files), `RESTART_REQUIRED` (the session runs
another copy, or one whose version differs from the source) or `NOT_INSTALLED`. The SessionStart hook warns when it is not CURRENT, and the
snapshot header shows `rpg-factory runtime <version> (<how it was loaded>)`. With a directory
marketplace, keep the checkout on a released commit: whatever is checked out is what sessions run.
install-status (and `/rpg-factory:doctor`) prints an informational `note:` when the source HEAD is not the
commit of tag `v<VERSION>` (e.g. `source 1.0.4 + 3 commits past v1.0.4`); it does not change the state.

Requirements:

- Claude Code 2.1+
- bash, jq, python3 (pyyaml; jsonschema is optional and used for schema validation), git
- `dotnet` or the Windows `dotnet.exe`, for .NET checks

The workspace root is `/mnt/c/Workspaces/UnityIndie`. Override it with `RPG_FACTORY_WORKSPACE`.

### Windows (Git for Windows bash + native Windows Python)

Supported and tested with `tests/run-all.sh` (the hooks run there in every Claude Code session on Windows).

- Git for Windows (its bash runs the hooks and the tests), `jq` on PATH (e.g. `winget install jqlang.jq`), and
  a real Python 3 that `python3` resolves to (the Python install manager provides `python3.exe`; the Microsoft
  Store stub alone is not enough: `python3 --version` must print a version).
- Set the workspace in Windows form: `RPG_FACTORY_WORKSPACE=C:/Workspaces/UnityIndie` (user environment).
  The guard finds the workspace from the command's directory first, so this variable never hides a second
  checkout of the workspace.
- The tests convert paths for native Windows programs themselves (`scripts/lib/compat.sh`); run them from
  git-bash, not from PowerShell or cmd.

Troubleshooting:

| Symptom | Cause and fix |
|---|---|
| The snapshot shows `python3 MISSING` or a tool as MISSING although it runs in bash | a plugin older than this release looked for `python3` without `.exe`; update the plugin. |
| `UnicodeEncodeError: 'charmap' codec` or `?` in Factory output | an old copy of the plugin (before UTF-8 output); update. To work around it: `PYTHONUTF8=1`. |
| `git-guard.test.sh` passes everything as `allow` | a test from before this release with `RPG_FACTORY_WORKSPACE` set in the shell; the suite now unsets it. |
| `pin-status` FAIL with `!= lock 'file:...'` | the client is in the local `file:` package toggle (human gate). Factory reports it; it never changes it. Restore the git pins with `toggle-packages.sh` before committing. |

### Codex CLI

The same checkout is also a Codex CLI plugin: `.codex-plugin/plugin.json` (same name, version and `./skills/`
directory as the Claude manifest) and a repo-local Codex marketplace in `.agents/plugins/marketplace.json`.

```bash
# from a local clone (the repo-local marketplace .agents/plugins/marketplace.json)
codex plugin marketplace add /mnt/c/Workspaces/UnityIndie/rpg-factory
# or from GitHub
codex plugin marketplace add Cuvara/rpg-factory
codex plugin add rpg-factory@rpg-factory
codex plugin list --marketplace rpg-factory --json  # rpg-factory installed and enabled at the source version
# then start Codex and review + trust the rpg-factory hooks: until they are trusted they do not run

# update: Codex installs a COPY ($CODEX_HOME/plugins/cache/rpg-factory/rpg-factory/<version>/); `plugin add`
# refreshes that copy from the source, also at an unchanged version (no remove, no version bump needed)
codex plugin marketplace upgrade rpg-factory        # Git marketplaces only; a local one reads the checkout
codex plugin add rpg-factory@rpg-factory            # after a new version or edits in the checkout; then restart the session
```

What works the same: the skills (factory-core, delivery and every specialised and tech skill, namespaced
`rpg-factory:<skill>`), `registry.json`, the routing, status, check and release scripts, and the advisory guards.
Codex hooks (`hooks/codex-hooks.json`) run `scripts/codex_hook.py` on SessionStart and on PreToolUse for `Bash`
(every shell, PowerShell included) and `apply_patch` (file edits, both sides of a move): it feeds the same git guard
and file guard and emits the same `rpg-factory advisory (high|warn): ...` context. Like the Claude hooks it never
blocks, never asks, exits 0 on any input, and resolves the plugin root itself (Codex passes `PLUGIN_ROOT`,
`PLUGIN_DATA` and a compatibility `CLAUDE_PLUGIN_ROOT`; none is required).

What differs:

- **Copy, not in place.** Unlike the Claude directory marketplace, a Codex session runs the installed copy, not
  the checkout: edits reach Codex sessions only after `codex plugin add rpg-factory@rpg-factory` again and a
  session restart (see above).
- **No slash commands.** Codex's install-time command migration skips the Factory command templates (they use
  `$ARGUMENTS` and inline shell), so the Codex manifest has no `commands`. Run the script behind them from the
  plugin root instead (the directory that holds the installed `skills/`); `factory-cmd.py help --json` lists them:

  | Verb | Claude Code | Codex / shell (`python3 -B <plugin root>/scripts/factory-cmd.py ...`) | Read-only |
  |---|---|---|---|
  | status | `/rpg-factory:status [--remote] [--json]` | `status [--remote] [--json]` | yes |
  | route | `/rpg-factory:route ...` | `route (--domain <id> \| --kind <kind>) \| <repo> <path>... [--lead <skill>] [--json]` | yes |
  | check | `/rpg-factory:check ...` | `check <repo> [<path>...] [--status] [--json]` | only with `--status` |
  | doctor | `/rpg-factory:doctor [--json]` | `doctor [--json]` | yes |
  | domain | `/rpg-factory:domain [<id>] [--json]` | `domain [<id>] [--json]` | yes |
  | workflow | `/rpg-factory:workflow ...` | `workflow plan\|status\|dispatch\|report <spec> [--json]` | yes |
  | pipeline | `/rpg-factory:pipeline ...` | `pipeline tier\|validate\|planner\|dispatch\|verdict\|gate\|cleanup [args]` | no (`verdict`, `cleanup` record state) |
  | ui, ui-figma, ui-components, ui-screen, ui-review | `/rpg-factory:ui <request>` ... | `ui [--json] [--project <dir>] [--uitoolkit-ref <ref>] <request>` | yes |
  | help | none | `help [--json]` | yes |
- **No Skill tool event.** Codex loads skills without a hookable tool call, so the Skill-hook behaviour (execution
  mode recording, auto-correcting a tech skill requested before factory-core, the tech-before-lead advisory) does
  not apply; the session follows factory-core's routing text instead.
- **Install state.** The Codex SessionStart hook warns when it cannot find a current Codex install; for details run
  `codex plugin list --marketplace rpg-factory --json`.
- **Hook trust.** Codex requires a trust review before plugin hooks run: after installing, review and trust the
  rpg-factory hooks; until then no guard advisory appears.

Details and the dogfood procedure: [docs/codex.md](docs/codex.md).

## Usage examples

```text
> Add a configurable tick-rate knob to the game server and expose it as a metric.
  factory-core → server-realtime (lead), server-ops leg for the env lines (contract server-knobs);
  dotnet test incl. Deploy passthrough tests; METRICS.md; CHANGELOG.

> Add `region` to EnterWorldResponse and ship it to the client.
  factory-core → wire-contract: server leg → Netcode Wire.cs leg → "ready to tag Netcode vX.Y.Z" (stop)
  → after your tag: pin-bump.

> Move the client to Netcode v0.46.0.
  factory-core → pin-bump: pin-plan.py, manifest+lock+hash, DOTS Sample recopy, CHANGELOG, pin-status.py.

> What is still open from yesterday's wire change?
  factory-status.py: rollout stage, READY_TO_TAG packages, unpinned releases, in-flight topic branches.

> Measure whether the new importance weighting improves bytes/player/tick.
  factory-core → measure: expected value + control + run id before running; bench.sh legs (load-run advisory).
```

Explicit invocation: `/rpg-factory:<skill> <task>`.

## Testlab (autonomous multiplayer tests)

`testlab/` runs real, rendered Unity players against an isolated backend with scripted input, then
grades the run from client traces and server-authoritative positions:

```
python3 testlab/testlab.py run S01          # 3-client smoke
python3 testlab/testlab.py suite full       # the regression suite
python3 testlab/testlab.py sweep S07 --levels 0,25,50,100,150,200
```

It needs the client's `NDC.TestLab` build (`testlab.py build-client`) and an rpg-mmo-server checkout
with the scratch-stack hooks. See `testlab/README.md`.

## Development

Architecture documentation and decision records are indexed in `docs/architecture/`.

- `registry.json` (schema v3) is the source of truth for module knowledge: modules, contracts,
  checks with parsers, human gates, `facts[]` with probe commands. It is built from fragments under `registry/`
  (`core.json`; `engineering/` by repo, skills, contracts; `domains/<domain>.json`) by `scripts/build-registry.py`,
  so parallel domain work edits different files; edit the fragments, rebuild, and commit both. Schema in
  `docs/registry.schema.json`; validated by `scripts/check-registry.sh` (paths exist, unique skill
  order, no duplicate module paths, one fallback per repo).
- Skills follow `skills/factory-core/references/skill-contract.md` and are linted by
  `tests/skills-lint.sh` (contract, plugin boundaries, no rules copied from the registry).
- `tests/run-all.sh` runs every local suite: guard bypass matrix, session state, worktree, check runner,
  factory-status fixtures, install-status, facts, routing properties and history replay, the live
  check scripts, Netcode headless tests, and `claude plugin validate --strict`. `--release` also
  requires the installed plugin to be CURRENT. It must report 0 failed.
- Changelog: each change adds a fragment `changelog.d/<topic>.md` (`### Added|Changed|Fixed|...`); `CHANGELOG.md`
  `[Unreleased]` stays empty, so parallel branches never conflict on it. `python3 -B scripts/changelog.py check|preview`
  validates and previews; `release X.Y.Z` writes the version section and removes the fragments (`changelog.d/README.md`).
- Releases of this plugin: `python3 -B scripts/release-check.py` (read-only) gates the tag - versions agree,
  the CHANGELOG section exists, `[Unreleased]` is empty and `changelog.d/` holds no fragment, the tag is new locally and on origin, HEAD is the
  `origin/main` merge commit, the tree is clean; `--verify-tag` checks the annotated tag afterwards and
  `--notes` prints the release notes. Order: `docs/releasing.md`.
- Skill line citations are checked against the code: `python3 -B scripts/checks/skill-citations.py
  [--skill <s>] [--suggest]` resolves every `path:line` at the repos' integration branches and fails on a
  moved symbol, an unanchored citation or a line past the end (`--suggest` prints the corrected line).
  `skills-lint.sh` runs its repo-free part; `run-all.sh` runs the fixture suite and the live check.
- New skills: `scripts/new-skill.py` scaffolds `SKILL.md` and the registry entry, `scripts/skill-touchpoints.py`
  lists every other place the skill must appear (skills-lint runs it for all skills); the order of work is the
  repo-local `.claude/skills/skill-author` skill.
- `tests/dogfood.sh` runs real headless Claude sessions and asserts which skills were invoked;
  `--installed` uses the installed plugin (no `--plugin-dir`) and asserts the runtime version.
- Codex packaging: `tests/codex-plugin.test.sh` (in run-all) checks the Codex manifest, marketplace, hook config and
  the hook adapter (exit 0 on any stdin, never a deny/block decision, advisory level per fixture);
  `tests/dogfood-codex.sh` (opt-in, spends tokens) installs the plugin into a throwaway `CODEX_HOME` and grades
  real `codex exec` sessions; `--dry-run` self-tests its grader offline.

## Known limitations

- **Unity tests run outside the shell.** They need the Unity Editor (through the Unity MCP on :23621) or CI, so they are always HUMAN_REQUIRED. Testing unreleased package code in the client requires the human-gated `toggle-packages.sh` flow.
- **dotnet in WSL.** Factory resolves the Windows `dotnet.exe` on PATH; build and test work through it. A Linux SDK may exist off PATH at `~/.dotnet/dotnet` (the Go interop tests find it there), but Factory checks do not use it, so the Linux AOT native interop check stays external (CI `ci-dotnet.yml`).
- **Local protoc is not the CI pin** (registry fact `protoc-ci-pin`). `generate.sh` output would drift locally; leave regeneration to CI, or install the pinned version.
- **No local cluster tooling.** kubectl, helm, promtool and kubeconform are not installed. Cluster checks are external and human-gated.
- **Plugin evals with Bash are blocked on this machine** (`claude plugin eval` refuses Bash because of a symlink in `~/.docker`). Behaviour is verified with deterministic tests and headless dogfood sessions instead.
- **The guard reads command text.** Anything it cannot see through gets a `warn` advisory; git run by a script file or a background process is not seen (the git-safety rules are the control there). Remote-only GitHub changes are only flagged by the guard (advisory, not blocked). Another agent runtime is outside all layers; Codex CLI is covered only with the rpg-factory Codex plugin installed and its hooks trusted (see "Codex CLI").
- **MCP tools are not inspected.** Unity-MCP asset/scene edits are controlled by the `unity-asset-edit` human gate (policy), not by a hook.
- **Evidence identity** covers the check's directory plus the paths of its module's same-repo dependencies (registry `depends_on`); untracked files count by name, size and mtime (not contents). Changes in *another* repo are not part of it (a package's new tag reaches a consumer through its pin file, which is in the consumer repo).
- **Hook cost:** one guard process per Bash/PowerShell call and one file-guard process per file tool call; no SessionStart repository scan and no post-command comparison (both left with the tripwire in 1.0.1). Python start-up alone is ~0.1 s on native Windows.
- **Pre-existing project issues** are recorded in `registry.json` `known_issues` and printed for the touched repos. They include stale docs, package CI SGL pins lagging the client, and the embedded package clones.

