# ECS and async worked examples

Verified 2026-12-25 against IndieRPGMMOAdventure origin/develop @ ed51679, UnityDots origin/main @ e4326b5
and UIToolkit origin/main @ 585a894 (0.13.0). Paths
are client-relative unless a package repo is named.

## HUD data path (ECS -> UI Toolkit)

`NetworkEntity` / `NetworkEntityState` (authoritative hp) / `LocalTransform` -> `HudStateSystem`
(`SimulationSystemGroup`, after netcode drain and prediction in `InitializationSystemGroup`;
compares before writing, position quantized to 0.1, `SetSingleton` only on change - `HudStateSystem.cs:97-110`)
-> `HudState` singleton -> `HudBridgeSystem`
(`PresentationSystemGroup`, a pure `Convert` override of the package's `EcsViewModelBridge`) ->
`HudSnapshot` (readonly struct) -> `HudSink` (`IViewModelSink<HudSnapshot>`, `Push`:
`Assets/Scripts/UI/Hud/Ecs/HudSink.cs:33`) -> `HudViewModel` property `Set` -> binding -> `HudView` / `HudView.uxml`.
The sink writes plain properties; the `Set` guard turns an identical push into no binding work, and no `VisualElement`
appears on the ECS side. The package's reference is `Samples~/EcsHud` (`VitalsHudViewModel`, a ViewModel that is its
own sink: `UIToolkit/Samples~/EcsHud/EcsHudSample.cs:106`).

- Host: `HudWorldBridge` (`[RequireComponent(typeof(UIDocument))]`, not DI-injected).
  `Update` polls the default world; `Install` builds the `HudView`, creates the `HudViewModel`, calls
  `view.Bind(viewModel)`, `HudEcsBootstrap.Install`, then `EcsSinkRegistration.Bind(bridge, sink)` -
  registering enables the bridge and arms its one-shot catch-up push; then `enabled = false`
  (`Assets/Scripts/UI/Hud/Ecs/HudWorldBridge.cs:88-108`).
- Teardown (`OnDestroy`, `HudWorldBridge.cs:111-121`): `registration.Dispose()` -> `HudEcsBootstrap.Uninstall(world)`
  -> `view.DestroySelf()`.
- Placement reasoning (`SimulationSystemGroup`) and the change-filter contract: `HudStateSystem.cs:21-31`.
- The assembly `NDC.Scripts.UI.Hud.Ecs` does not reference `NDC.Scripts.DI`; constants it shares
  with DI are duplicated deliberately (`HudStateSystem.cs:37-43`).

## DOTS presentation bridge (`Assets/Scripts/DI/Dots/DotsWorldBridge.cs`)

- Injected by `MainSceneScope`'s build callback (`[Inject] Construct`, lines 178-192); inert while
  `client == null`. `Update` installs once (`TryInstall`, 288-367), then ticks the binder.
- Install order: `DotsSimulationBootstrap.InstallSimulationSystems` -> catalog -> resolver +
  `DotsEntityView` -> `DotsNetcodeBootstrap.Install` -> `WorldViewBinder` -> optional
  `DotsPredictionBootstrap.Install` -> session modules -> `EntityElevationBootstrap.Install` ->
  `Reconnected` hook -> prewarm.
- Teardown (`OnDestroy`, 521-565) is the reverse: prediction, elevation, netcode with mirrors, session modules,
  catalog; then provider `Release` per catalog key (assets after instances). The dots view systems
  are root-scoped and stay.
- Prewarm is a `Task`; `TryFinishPrewarm` checks `IsCompleted` / `IsFaulted` each frame from
  `Update` instead of awaiting (lines 436-458) - frame-polling keeps the result on the main thread.

## Async seams

| Where | Type | Why |
|---|---|---|
| `MainSessionDriver.RunAsync` | `async UniTaskVoid` + `.Forget()` | entry point, owned CTS cancelled in `Dispose` (`RunAsync`: `MainSessionDriver.cs:297-314`; `Dispose`: `:543-563`) |
| `MainSessionFlow.IEndpoint`, `RunAsync` | `Task` | `NDC.Scripts.Session` references nothing, not even UniTask; `MainSessionDriver.Endpoint` adapts with `async Task` wrappers (`MainSessionDriver.cs:620,698-710`) |
| Nakama services, `AddressableAssetLoader` | UniTask | `Assets/Scripts/Nakama/**`, `Assets/Scripts/UI/AddressableAssetLoader.cs` |
| `IViewAssetProvider`, `IViewPrefabLoader`, `LeasedViewAssetProvider` | `Task<GameObject>` | package interface `UnityDots/Runtime/Provisioning/IViewAssetProvider.cs:44`; main thread only |

No client code uses `Task.Run`, `ConfigureAwait` or a thread-pool switch; keep it that way for
anything touching Unity objects.

## Test templates

EditMode ECS lifecycle (`[SetUp]` / `[TearDown]`: `Assets/Tests/Editor/HudEcsLifecycleTests.cs:30-42`):

```csharp
[SetUp]    public void SetUp()    { this.world = new World("MyFixture"); }
[TearDown] public void TearDown() { if (this.world is { IsCreated: true }) this.world.Dispose(); }
// install via the production bootstrap, then update the groups/systems directly
// (world.GetExistingSystemManaged<SimulationSystemGroup>().Update(), bridge.Update(); lines 60,121)
```

PlayMode UI (`LogAssert` and `[UnityTest]`: `Assets/Tests/Runtime/HudViewBindingTests.cs:49-51,100-133`):

```csharp
[UnityTest]
public IEnumerator Binding_Works() => UniTask.ToCoroutine(async () => { /* await frames, assert */ });
```

`[UnityTest]` resets `LogAssert` state after `[SetUp]`, so set `LogAssert.ignoreFailingMessages`
from code the test body calls (`BuildPanelRoot`, `HudViewBindingTests.cs:46-51`), not in `[SetUp]`.

ViewModels, sinks and flows need neither: plain NUnit against fakes (`HudSinkTests`:
`Assets/Tests/Editor/HudSinkTests.cs:14`; `HudViewModelTests`: `Assets/Tests/Editor/HudViewModelTests.cs:12`;
`MainSessionFlowTests`).
