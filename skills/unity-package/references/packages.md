# Package map: Netcode, UnityDots, UIToolkit, UnityVFX

Verified 2026-09-30 from each repo's working tree (`git`, `package.json`, `*.asmdef`,
`.github/`, `Documentation~/`) and `gh repo view`. Re-check versions and pins before quoting them.

## Common to Netcode, UnityDots and UIToolkit (not UnityVFX)

- Repo root **is** the package root (`package.json`, `CHANGELOG.md`, `README.md`, each with `.meta`).
- `unity: "6000.3"`; every Unity CI job uses the Unity version of fact `unity-editor-version` via `game-ci/unity-test-runner`.
- `release.yml` on `v*` tag: tag must equal `package.json` version, notes = the
  `## [X.Y.Z]` section, GitHub Release, then `npm publish` of `@cuvara/<name>` to GitHub Packages.
- `release-reminder.yml` warns on push to the integration branch while the version is untagged.
  Never tags.
- No `CLAUDE.md` in any of them.
- Client consumes them as git-tag pins and lists all three in `Packages/manifest.json`
  `testables` (current pins: `scripts/checks/pin-status.py` or `factory-status.py`, never this file).

## Netcode - `com.cuvara.netcode`

| Item | Value |
|---|---|
| Remote / integration | `Cuvara/Netcode`, **`develop`** (GitHub default; CI on push develop/main, PR into develop/main) |
| Version | live: `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/package-ready.py Netcode` / `factory-status.py` |
| Branches seen (naming examples, not current versions) | `feat/view/...`, `fix/samples/...`, `perf/snapshot/...`, `chore/release/0.44.0`, `release/v0.43.0`, `sync-main/v0.41.0` (bot) |
| Commits (examples) | `feat(view): ... (#163)`, release commit `chore(release): 0.45.0 (#176)` = `package.json` + `CHANGELOG.md` only |
| Deps | unitask 2.5.11, System.Runtime.CompilerServices.Unsafe 6.0.0, unitywebrequest, physics modules; optional VContainer 1.18.0 (`x-optionalDependencies`) |

Assemblies: `Runtime/Cuvara.Netcode.Runtime`, `Runtime/Bootstrap/Cuvara.Netcode.Bootstrap`,
`Runtime/DI/Cuvara.Netcode.DI` (both gated on `CUVARA_NETCODE_VCONTAINER` - VContainer is
optional), `Tests/Editor/Cuvara.Netcode.Tests.Editor`, `Tests/Runtime/Cuvara.Netcode.Tests.PlayMode`.
Runtime folders: Auth, Bootstrap, Client, Codec, Connection, Content, Crypto, DI, Diagnostics,
Interpolation, Json, Plugins, Prediction, Protocol, Snapshot, Transport, View, World.

Samples: 18 listed in `package.json` `samples[]` / 18 folders; 17 asmdefs named after the
folder without prefix (`KcpProbe`, `DOTSSample`, ...). `DemoBootstrap` has no asmdef.
`Samples~/DOTSSample` is the client's play build (copied byte-for-byte; see pin-bump).

Docs (`Documentation~/`): `NETCODE.md` (architecture, "Regenerating the schema types"),
`WIRE-PROTOCOL.md`, `PREDICTION.md`, `INTERPOLATION.md`. Release procedure: `README.md`
"Branching and releases".

Generated / vendored: `Runtime/Protocol/Generated/Wire.cs` (server copy, byte-identical today);
`Runtime/Plugins/Google.Protobuf.dll` (fact `netcode-vendored-protobuf`, matches server `GameServer.csproj`),
`Runtime/Plugins/BouncyCastle.Cryptography.dll`; `Runtime/link.xml` preserves them.
`Runtime/Protocol/WireProtocolVersion.cs`: `Current = 2` (line 54), mirrors Go
`shared/messages.WireProtocolVersion` and server `GameServer/Net/WireProtocol.cs`; bump rules
are in its XML doc.

CI (`.github/workflows/ci.yml`), 9 check runs expected on a PR:

| Job | Proves | Local equivalent |
|---|---|---|
| `Validate package` | package.json fields, CHANGELOG `[version]`, `check_metas.py`, prints asmdef names | dev-loop §1 |
| `Headless tests (dotnet)` | `Tests~/Headless` via `dotnet test` + trx counter assert (`executed > 0`) | dev-loop §2 |
| `Compile samples (<unity>)` | every sample imported into a bootstrapped project compiles | none (Unity) |
| `Unity Tests (<unity>)` | EditMode tests, result XML asserted non-empty | client toggle, dev-loop §3 |
| `Install probe (bare / openupm-registry-only / documented-prereqs / no-vcontainer)` | consumer installs; last two `required` | none |
| `Generated Wire.cs matches the backend` | `cmp` with server `develop` Wire.cs | dev-loop §2 |

CI manifests pin their own `com.rpgmmo.shared-gamelogic` tag (a `sgl-pin` watcher; `factory-status.py` shows it). Also `sync-main.yml` (on tag: PR
moving `main` to the tag, auto-merge).

## UnityDots - `com.cuvara.dots`

| Item | Value |
|---|---|
| Remote / integration | `Cuvara/UnityDots`, **`main`** (only remote branch; local `develop` has no upstream). CI on push main/develop, PR into any branch |
| Version | live: `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/package-ready.py UnityDots` / `factory-status.py` (a bumped package.json with an undated section is not releasable) |
| Branches / commits seen (examples) | `feat/samples-phase-b`, `release/v0.29.0`; `feat: ... (#31)`, `chore: release v0.29.0 — ...` |
| Deps | entities 6.6.0, burst 2.0.0, collections 6.6.0, mathematics 1.4.0 |

Assemblies (folder -> name): `Runtime` -> `Cuvara.DOTS.Runtime`, `Runtime.DI` -> `Cuvara.DOTS.DI`,
`Runtime.GameFoundation` -> `Cuvara.DOTS.GameFoundation`, `Runtime.GameLogic` -> `Cuvara.DOTS.GameLogic`,
`Runtime.Netcode` -> `Cuvara.DOTS.Netcode` (gated `CUVARA_NETCODE`), `Runtime.Netcode.Prediction`
-> `Cuvara.DOTS.Netcode.Prediction`, `Runtime.Physics` -> `Cuvara.DOTS.Physics`, `Editor` ->
`Cuvara.DOTS.Editor`. Tests: `Tests/Editor` `Cuvara.DOTS.Tests.Editor`, `Tests/Runtime`
`.Tests.Runtime`, `Tests/Editor.DI` `.Tests.DI`, `Tests/Editor.GameLogic` `.Tests.GameLogic`,
`Tests/Editor.Netcode` `.Tests.Netcode`, `Tests/Editor.Physics` `.Tests.Physics`,
`Tests/Editor.Prediction` `.Tests.Prediction`.

Samples: AnimationAndEvents, HybridViews, NetworkedPrediction, PhaseBShowcase (3 asmdefs:
root, `Lifecycle/...Netcode`, `Physics/...Physics`), StressBenchmark; asmdefs `Cuvara.DOTS.Samples.*`.

Docs (`Documentation~/`): OVERVIEW, RELEASE (branch/PR/version/migration/compatibility line/
checklist), SUPPORT-MATRIX (feature classification, §4 compatibility rows, §5 platform gaps;
header still says "as of 0.27.1"), MODULE-LIFECYCLE, NETCODE-INTEGRATION, NETWORK-LIFECYCLE,
PHYSICS, VIEW-PROVISIONING, CAMERA-FOLLOW, CONFIG-VALIDATION, MINIMAP-OVERLAY. Also root `ROADMAP.md`.

CI: `Validate package` (+ `test_assert_test_floors.py` self-test) and 6 Unity rows, each
`testMode: all`, samples imported, `inventory_assemblies.py`, then `assert_test_floors.py`:

| Row | Floors (`Cuvara.DOTS.Tests.*`) |
|---|---|
| netcode absent | Editor>=100 Runtime>=29 GameLogic>=41 Netcode==0 Prediction==0 Physics==0 DI==0 |
| netcode present | Editor>=100 Runtime>=29 GameLogic>=41 Netcode>=47 Prediction>=19 Physics==0 |
| no optional packages | Editor>=100 Runtime>=29 GameLogic==0 Netcode==0 Prediction==0 Physics==0 DI==0 |
| physics present | Editor>=100 Runtime>=29 Physics>=35 GameLogic==0 Netcode==0 Prediction==0 DI==0 |
| full stack | Editor>=100 Runtime>=29 GameLogic>=41 Netcode>=47 Prediction>=19 DI>=5 Physics==0 |
| GameFoundation present | Editor>=100 Runtime>=29 GameLogic==0 Netcode==0 Prediction==0 Physics==0 |

Rows pin their own SGL and Netcode tags (`factory-status.py` compares them with the client).
Moving them is a deliberate task with a compatibility line (RELEASE.md §4).

## UIToolkit - `com.cuvara.uitoolkit`

| Item | Value |
|---|---|
| Remote / integration | `Cuvara/UIToolkit`, **`main`**. CI on push main/develop, **PR into `main` only** |
| Version | live: `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/package-ready.py UIToolkit` / `factory-status.py` |
| Commits seen (examples) | `fix(uitoolkit): ...`, `chore: release v0.7.2 — ...`, `ci: ... (#12)` |
| Deps | unitask 2.5.11, uielements module, VContainer 1.18.0 (no shared-gamelogic, no sgl pin in CI) |

Assemblies: `Runtime/Cuvara.UIToolkit`, `Runtime/Ecs/Cuvara.UIToolkit.Ecs`,
`Runtime/TestSupport/Cuvara.UIToolkit.TestSupport`, `Runtime/VContainer/Cuvara.UIToolkit.VContainer`,
`Editor/Cuvara.UIToolkit.Editor`; tests `Tests/Editor/Cuvara.UIToolkit.Editor.Tests`,
`Tests/Runtime/Cuvara.UIToolkit.Tests`, `Tests/Runtime/Ecs/Cuvara.UIToolkit.Ecs.Tests`,
`Tests/Runtime/Flow/Cuvara.UIToolkit.Flow.Tests`. Samples EcsHud, LoadingFlow,
NotificationPopup, ScreenFlow (`Cuvara.UIToolkit.Samples.*`; ScreenFlow's asmdef `name` is
`...ScreenFlowScene`, file name `...ScreenFlow` - pre-existing mismatch).

Docs (`Documentation~/`): `CI.md` (what CI proves; its "Samples~ is not compiled" line is stale,
`ci.yml` has a `samples` job), `UXML-CODEGEN.md`, `HYBRID-DATA-BINDING.md`, `LIFECYCLE-PLAN.md`.

Codegen: core `Editor/Codegen/Core/*.cs` (Unity-free by contract); Editor menu
`Assets/Cuvara/Generate UXML Bindings` enrols a UXML, `UxmlBindingPostprocessor` regenerates
enrolled ones on reimport; `Tools~/UxmlCodegenCli` (net10.0) compiles the same core and only
**checks**. Enrolled: `Tests/Runtime/Generated/ConfirmPopup.uxml.g.cs`,
`Samples~/EcsHud/Generated/VitalsView.uxml.g.cs` (Samples~ is not imported in this repo, so no
Editor auto-regen there).

CI, 5 check runs: `Validate package` (fields, no `com.gdk.core`/`com.gdk.3rd` dependency,
`check_standalone.py`, `check_uss_prefix.py`, CHANGELOG, `check_metas.py`, `check_samples.py`,
asmdef names), `Compile samples (<unity>)`, `Unity Tests (<unity>)` (total>0 assert,
project also installs entities 6.6.0 + inputsystem 1.20.1), `Install probe (bare)`
(informational), `Install probe (documented)` (required). `version-bump.yml`
(workflow_dispatch: `npm version` + CHANGELOG heading, commits and pushes as a bot - a push,
so never trigger it without the user).

`CHANGELOG.md` is mixed UTF-8 / cp1252 (first invalid byte 0x97 at offset 1559).

## UnityVFX - `com.cuvara.vfx`

Verified 2026-11-27 from the `UnityVFX` working tree (branch `feat/skills/vfx-graph`; `main` holds only
the design commit until the run lead integrates).

| Item | Value |
|---|---|
| Repo / integration | `UnityVFX/` (registry key `unityvfx`), release branch **`main`**; no remote yet (target `Cuvara/UnityVFX`). CI on push main/develop, PR into `main` |
| State | untagged, unpublished, no client pin: pin-bump does not apply until the owner tags (`factory-status.py` reports it untagged and unpinned) |
| Version | live: `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/package-ready.py UnityVFX` / `factory-status.py`; `unity: "6000.6"`; Sandbox editor, VFX Graph and Unity-MCP versions: registry facts |
| Modules | `unityvfx.runtime`, `unityvfx.editor`, `unityvfx.effects` (`Effects/`: one folder per shipped effect, recipe is the source of truth), `unityvfx.library` (`Library/`: pieces shared by effects and the capture stage, today `Library/Grid`), `unityvfx.samples` (`Samples~/`: Showcase, linked into the Sandbox at `Sandbox~/Assets/Showcase`), `unityvfx.sandbox`, `unityvfx.tests`, `unityvfx.package`, fallback `unityvfx.root` |

Assemblies: `Runtime/Cuvara.VFX`, `Editor/Cuvara.VFX.Editor`, `Editor/Bridge/Unity.Testing.VisualEffectGraph.Editor`
(the bridge: VFX Graph internals are reached through that friend assembly name, which is in VFX Graph's
`InternalsVisibleTo` list - `Documentation~/DESIGN.md` "VFX Graph internals"; known issue
`vfx-graph-internal-api`), tests `Tests/Editor/Cuvara.VFX.Editor.Tests` (EditMode),
`Tests/Runtime/Cuvara.VFX.Tests` (PlayMode); fixture `Tests/Fixtures/BurstQuads/`.

Authoring an effect, recipe, `.vfx` graph, capture or Showcase scene: load `rpg-factory:vfx-graph`; this
file only maps the package.

Sandbox: `Sandbox~/` is the package's own Unity project (URP, VFX Graph, Unity-MCP). Open it
only through `python Tools~/setup-sandbox.py --open` and pass the open path it prints, never `Sandbox~`
(`Documentation~/AUTHORING.md` "Sandbox"); close with `--close`. Never open the client's editor for it.

Docs (`Documentation~/`): `AUTHORING.md` (Sandbox, `Tools~/vfxcli.py` verbs, recipe format, pitfalls,
"Differences from DESIGN.md" - the built formats win), `CAPTURE.md`, `CI.md`, `DESIGN.md`; schemas in
`Schemas~/`. A recipe change rebuilds its `.vfx` and its capture.

CI (`.github/workflows/ci.yml`, `Documentation~/CI.md` "Jobs"): `validate` (no Unity: `check_package_json.py`,
`check_changelog.py`, `check_metas.py`, `check_asmdefs.py`, `check_schemas.py`, `check_recipes.py`; the
last two need `jsonschema`), `licence`, and `editmode` / `playmode` in a copy of the Sandbox, skipped
(not failed) without the `UNITY_LICENSE` secret. No `release.yml` yet.
