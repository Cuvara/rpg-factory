# UI and HUD procedure

Verified 2026-12-25 against IndieRPGMMOAdventure `develop` and `com.cuvara.uitoolkit` v0.13.0 (the client still pins v0.12.0 until
task client-pin-013 lands; 0.12 already has the MVVM API). Sources: `docs/UI-ARCHITECTURE.md` (authoritative),
`docs/HUD-BRIDGE.md`, the package's `Documentation~/MVVM.md`, `.github/workflows/uxml-codegen-drift.yml`, `Assets/Scripts/UI/`.

## Which technology

| UI | Technology | Where |
|---|---|---|
| Screens / application UI | UI Toolkit, MVVM: UXML + USS + ViewModel + View, VContainer | `Assets/Scripts/UI/<Name>/` (one UI assembly, see "A new screen") |
| World-space / combat UI (HP bars, damage numbers, indicators, anything with a Transform, Animator, DOTween, VFX, pooled) | Prefab / uGUI - permanent, not legacy | prefab next to its feature |

MVVM is the only UI pattern; the package's presenter bases are removed (`Documentation~/MIGRATION-0.13.md`).

## The client's reference screens

| UI | Files in `Assets/Scripts/UI/` | Hosted by |
|---|---|---|
| Shop (navigator screen) | `ShopViewModel` (`Assets/Scripts/UI/Shop/ShopViewModel.cs:28`, `BaseScreenViewModel<string>`), `ShopView` (`Assets/Scripts/UI/Shop/ShopView.cs:15`), `ShopRowView` (`Assets/Scripts/UI/Shop/ShopRowView.cs:21`) | `RegisterScreen` (`Assets/Scripts/DI/MainSceneInstaller.cs:54`), opened through `IScreenNavigator` |
| Gameplay panel (stat block, statuses, inventory) | `GameplayPanelViewModel` (`Assets/Scripts/UI/Gameplay/GameplayPanelViewModel.cs:38`, a `BindableViewModel`), `GameplayPanelView` (`Assets/Scripts/UI/Gameplay/GameplayPanelView.cs:20`), `InventoryRowView` (`Assets/Scripts/UI/Gameplay/InventoryRowView.cs:18`) | `GameplayPanelDriver` entry point (`Assets/Scripts/DI/MainSceneInstaller.cs:63`); outside the navigator, the driver calls `view.Bind(viewModel)` |
| HUD | `HudViewModel` (`Assets/Scripts/UI/Hud/HudViewModel.cs:28`), `HudView` (`Assets/Scripts/UI/Hud/HudView.cs:29`, generated `HudView.uxml.g.cs`) | `HudWorldBridge` (`Assets/Scripts/UI/Hud/Ecs/HudWorldBridge.cs:39`), outside the navigator |

`Assets/Scripts/UI/Hud/Currency/` still holds a legacy `CurrencyHudPresenter`/`ICurrencyHudView` pair awaiting migration to a
ViewModel + View. Never copy it.

## A new screen

1. Files: `<Name>.uxml`, `<Name>.uss`, `<Name>ViewModel.cs`, `<Name>View.cs` (`partial`, generated `Generated/<Name>View.uxml.g.cs`),
   a row view per list (`<Name>RowView.cs`, `BaseBindableItemView<TRowVm>`), `I<Name>Service.cs`/`<Name>Service.cs` if screen-specific.
   Start from the package's Screen Creator (it writes the ViewModel + View pair), then edit.
2. The ViewModel derives `BaseScreenViewModel[<TModel>]` (popup: `BasePopupViewModel`), exposes `[CreateProperty]` properties
   (every write through `Set`), `UICommand`/`AsyncUICommand` actions and `BindableList` lists, all assigned in the constructor;
   it subscribes to services in `OnInitializeAsync` through `ScreenSubscriptions`. The View derives `BaseBindableView<TViewModel>`
   and declares every binding in `OnBind(vm, ViewBindings b)`. Rules and lifecycle: the package's `Documentation~/MVVM.md`;
   checks: `rpg-factory:ui-validation`. Not the GameFoundation classes of the same names in `Packages/com.gdk.core` - those are orphaned.
3. Register in the scope that owns the screen with `RegisterScreen<TViewModel, TView>(key, options)`
   (`Assets/Scripts/DI/MainSceneInstaller.cs:54`) and open it with `IScreenNavigator.PushAsync<TViewModel, TModel>(model)`.
   The navigator itself is registered in the same installer (`ScreenRegistry`, `ScreenNavigator`).
4. The ViewModel holds no `UIDocument`, `VisualElement`, `DataBinding`, UXML or USS; the View holds no service or network call.
   Tests: ViewModel as plain C# with fakes (`HudViewModelTests` (`Assets/Tests/Editor/HudViewModelTests.cs:12`));
   wiring in PlayMode (`HudViewBindingTests` (`Assets/Tests/Runtime/HudViewBindingTests.cs:26`)).
5. Lists use `b.List` / `b.Grid` with a `BindableList` and `ReplaceAll`; no per-frame UI work.
6. **Where the folder goes today:** `Assets/UI/` does not exist and has no asmdef; the one UI assembly `NDC.Scripts.UI` roots at
   `Assets/Scripts/UI/`, so new screens go under `Assets/Scripts/UI/<Name>/` (the Shop and Gameplay precedent). Creating
   `Assets/UI/Screens/` needs a new asmdef + `.meta` - ask the user before starting that tree.

## UXML codegen

- Every enrolled `X.uxml` has `Generated/X.uxml.g.cs` committed, byte-exact to the generator.
  The Editor regenerates on UXML save. A `.uxml-namespace` file pins the namespace
  (`Assets/Scripts/UI/Hud/.uxml-namespace` = `Scripts.UI.Hud`).
- CI `uxml-codegen-drift.yml` runs on PRs touching `**/*.uxml`, `**/*.uxml.g.cs`,
  `Packages/packages-lock.json` (excluding `Assets/Samples/**`): it clones `com.cuvara.uitoolkit`
  at the commit `packages-lock.json` pins and runs
  `dotnet run --project <pkg>/Tools~/UxmlCodegenCli/UxmlCodegenCli.csproj -- <pkg> Assets`.
- Local reproduction is only meaningful with a UIToolkit checkout at the pinned commit; the
  workspace `UIToolkit/` clone may be at another commit, and `dotnet run` writes `bin/obj` into it.
  Default: leave it to CI and report HUMAN_REQUIRED (external).
- Renaming an element in UXML breaks compilation in the View's `OnBind` (`AssignQueries` typed fields) - that is the
  intended failure, fix the View, not the generated file.

## HUD data path (do not bypass)

ECS -> `HudStateSystem` -> `HudState` -> `HudBridgeSystem` (`Assets/Scripts/UI/Hud/Ecs/HudBridgeSystem.cs:25`) -> `HudSnapshot` ->
`HudSink` (`Assets/Scripts/UI/Hud/Ecs/HudSink.cs:23`, an `IViewModelSink<HudSnapshot>` whose `Push` writes the ViewModel) ->
`HudViewModel` <- `HudView` bindings. `HudWorldBridge` builds the `HudView`, binds it, registers the sink with
`EcsSinkRegistration` and tears down in the reverse order. How each hop, the install and the teardown work:
`rpg-factory:unity-client-tech` (`references/ecs-and-async.md` there).

Adding a HUD field: extend `HudState` (+ `IEquatable`), the aggregator, `HudSnapshot`, the `HudSink` push, the ViewModel
`[CreateProperty]` property (written through `Set`), the UXML element + regenerated queries + the binding in `HudView.OnBind`,
and the tests (`HudSnapshotTests`, `HudSinkTests`, `HudViewModelTests`, `HudEcsLifecycleTests`, and PlayMode
`HudViewBindingTests`). `HudSinkTests` (`Assets/Tests/Editor/HudSinkTests.cs:14`) and `HudViewModelTests` are EditMode, plain NUnit.
Connection state is deliberately not in ECS; it belongs to a ViewModel subscribing to `NetworkClient` events.
