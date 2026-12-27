# UI Toolkit and VContainer patterns

Verified 2026-12-25 against UIToolkit origin/main @ 585a894 (com.cuvara.uitoolkit 0.13.0) and the client
origin/develop @ ed51679. Paths:
`UIToolkit/...` for the package, client paths relative to `IndieRPGMMOAdventure/`. The pattern is the package's
`Documentation~/MVVM.md`; removed and renamed types: `Documentation~/MIGRATION-0.13.md`. Design rules
(10 questions, layering) are the client's `docs/UI-ARCHITECTURE.md` "Before implementing anything" and
"Layers, and what each may know"; this page is
how the code does it. MVVM is the only screen pattern: there is no presenter layer and no `IXxxView` interface.

## Layers of one screen

| Layer | Owns | Never |
|---|---|---|
| View (`BaseBindableView`, `UIToolkit/Runtime/View/BaseBindableView.cs:25`; derives `BaseUIToolkitView`) | UXML queries, bindings declared in `OnBind` | services, network, game state, navigation decisions |
| ViewModel (`BindableViewModel`, `UIToolkit/Runtime/ViewModel/BindableViewModel.cs:43`; screens derive `BaseScreenViewModel`, `UIToolkit/Runtime/Flow/BaseScreenViewModel.cs:40`) | display state as `[CreateProperty]` properties, commands, subscriptions, navigation through `Nav` | `UIDocument`, `VisualElement`, `DataBinding`, `StyleLength`, the View |
| Row view (`BaseBindableItemView`, `UIToolkit/Runtime/Collections/BaseBindableItemView.cs:27`) | its row elements and row bindings | the list's data source |
| Service (VContainer singleton) | domain state, network | anything UI |

Client examples: `ShopViewModel` (`Assets/Scripts/UI/Shop/ShopViewModel.cs:28`) with `ShopView`
(`Assets/Scripts/UI/Shop/ShopView.cs:15`) and `ShopRowView` (`Assets/Scripts/UI/Shop/ShopRowView.cs:21`);
`GameplayPanelViewModel` (`Assets/Scripts/UI/Gameplay/GameplayPanelViewModel.cs:38`) with `GameplayPanelView`
(`Assets/Scripts/UI/Gameplay/GameplayPanelView.cs:20`) and `InventoryRowView` (`Assets/Scripts/UI/Gameplay/InventoryRowView.cs:18`);
`HudViewModel` (`Assets/Scripts/UI/Hud/HudViewModel.cs:28`) with `HudView` (`Assets/Scripts/UI/Hud/HudView.cs:29`).
`Assets/Scripts/UI/Hud/Currency/` still holds a legacy presenter pair awaiting migration; never copy it.

## Binding

- ViewModel setters go through `Set(ref field, value)` (`BindableViewModel.Set`: `UIToolkit/Runtime/ViewModel/BindableViewModel.cs:65`),
  which raises `propertyChanged` only on a real change; `NotifyAlso` (`:97`) raises a dependent property.
  Every bound property is `[CreateProperty]`; paths use `nameof`. A bound source that does not notify is
  version-polled every UI update: never bind one.
- The view declares bindings in `OnBind(vm, b)`; the base sets `Root.dataSource` and releases every binding
  on `Unbind` (`BaseBindableView.OnBind`: `UIToolkit/Runtime/View/BaseBindableView.cs:107`). Calls:
  `b.Text`, `b.Visible`, `b.Enabled`, `b.OneWay` (a converter for non-string targets such as `style.width`),
  `b.ClassToggle`, `b.Observe` (`ViewBindings.cs:52-116`), shown by `HudView.OnBind`
  (`Assets/Scripts/UI/Hud/HudView.cs:37-47`) and `GameplayPanelView.OnBind` (`Assets/Scripts/UI/Gameplay/GameplayPanelView.cs:30-43`).
- TwoWay only on input fields, through `b.Value` (`ViewBindings.Value`: `UIToolkit/Runtime/View/ViewBindings.cs:144`; it accepts
  a `BaseField<T>` only). An action is a command: `UICommand` / `AsyncUICommand` plus `b.Command(button, cmd)`
  (`ViewBindings.Command`: `UIToolkit/Runtime/View/ViewBindings.cs:155`); the button is enabled exactly while `CanExecute`; call
  `RaiseCanExecuteChanged()` from the setter of whatever the predicate reads. Navigation is never a binding
  side effect (`Documentation~/MVVM.md` "Binding rules").
- Other element events go through `b.Clicked`, `b.On<TEvent>` and `b.Add(IDisposable)` (`ViewBindings.cs:190,208,379`),
  never a raw `+=` on an element.
- `.uxml` edits regenerate `Generated/*.uxml.g.cs` through the codegen; commit both (client-integration rule).
  `AssignQueries` resolves the generated typed queries (`Documentation~/UXML-CODEGEN.md`).

## Lists and grids (virtualization)

- Rows are `BaseBindableItemView<TItem>` over a row ViewModel, bound through the screen's `OnBind`:
  `b.List` (`ViewBindings.List`: `UIToolkit/Runtime/View/ViewBindings.cs:232`), `b.Grid` (`:319`), `b.MultiTemplateList` (`:349`).
  The factory runs once per visible slot, not per item; recycling only re-points the row's data source.
  Every row view, pooled ones included, is disposed with the bindings (`ItemViewDisposal.DisposeAll`:
  `UIToolkit/Runtime/Collections/UIToolkitGridAdapter.ItemViews.cs:189`). The two-argument adapters behind them are
  `UIToolkitGridAdapter` (`UIToolkit/Runtime/Collections/UIToolkitGridAdapter.ItemViews.cs:39`) and
  `UIToolkitMultiTemplateListAdapter` (`UIToolkit/Runtime/Collections/UIToolkitMultiTemplateListAdapter.ItemViews.cs:59`;
  `DynamicHeight` when rows differ, `:110`); prefer the `b.` calls, which release them for you.
- The list source is a `BindableList<T>` exposed as a get-only property and filled with `ReplaceAll`
  (`BindableList.ReplaceAll`: `UIToolkit/Runtime/ViewModel/BindableList.cs:159`), never by replacing the instance
  (`GameplayPanelViewModel.Rows`: `Assets/Scripts/UI/Gameplay/GameplayPanelViewModel.cs:107`).
- Client row views: `b.List(...)` in `GameplayPanelView.OnBind` (`Assets/Scripts/UI/Gameplay/GameplayPanelView.cs:30-43`), whose
  `InventoryRowView.OnBind` forwards clicks to the panel's commands (`Assets/Scripts/UI/Gameplay/InventoryRowView.cs:43-48`).
  A row ViewModel exposes only data; the parent ViewModel owns the commands.
- No per-frame UI work: refresh on events or a throttled tick
  (`StatsInterval`, 0.1 s: `Assets/Scripts/DI/GameplayPanelDriver.cs:49,164-167`).

## Screen flow and lifecycle

- Navigation is `IScreenNavigator` only (`UIToolkit/Runtime/Flow/IScreenNavigator.cs:49`; `PushAsync<TViewModel>`,
  `ReplaceAsync`, `PopAsync`, `PopToRootAsync`, `HandleBack`: `:73-108`); a ViewModel reaches it as `Nav`
  (`BaseScreenViewModel.Nav`: `UIToolkit/Runtime/Flow/BaseScreenViewModel.cs:53`). Every screen ViewModel is an `IUIToolkitScreen`
  (`UIToolkit/Runtime/Flow/IUIToolkitScreen.cs:20`; `IScreenNavigator.Top` is typed by it). Popups/modals are a
  registration option (`RegisterPopup`, `UIToolkit/Runtime/VContainer/ScreenFlowRegistration.cs:103`). Never GameFoundation's
  screen manager (client-integration rule).
- ViewModel hooks: `OnInitializeAsync(subs, ct)` (or `OnInitializeAsync(model, subs, ct)` for
  `BaseScreenViewModel<TModel>`), `OnActivate`, `OnDeactivate`, `OnSuspend`, `OnResume`, `OnBackRequested`
  (`BaseScreenViewModel.OnInitializeAsync`: `UIToolkit/Runtime/Flow/BaseScreenViewModel.cs:134-152`). The view binds before
  `OnInitializeAsync`, so commands and lists exist from the constructor. The token is the protected `Lifetime`
  (`:62`), cancelled when the screen closes: pass it to every async call and to `AsyncCommand(...)`
  (`BaseScreenViewModel.AsyncCommand`: `UIToolkit/Runtime/Flow/BaseScreenViewModel.cs:157`); a ViewModel never creates or cancels its own CTS for
  screen work. No `IStartable` for screen open logic, no `ITickable` on a ViewModel, no `async void` in
  `Runtime/Flow/`. If `OnInitializeAsync` throws, the half-built screen is disposed and never reaches the stack.
- Subscriptions to services go through `ScreenSubscriptions` (`UIToolkit/Runtime/Flow/ScreenSubscriptions.cs:33`):
  `subs.AddAction(() => service.Changed -= handler)` and `subs.Add(IDisposable)` in `OnInitializeAsync`; everything is undone when
  the screen closes (`ShopViewModel.OpenAsync`: `Assets/Scripts/UI/Shop/ShopViewModel.cs:85-98`).
  Outside the flow (the gameplay panel), the host calls `view.Bind(viewModel)` and, on teardown, `view.DestroySelf()`
  (which unbinds) before the ViewModel is disposed (`GameplayPanelDriver.Start`: `Assets/Scripts/DI/GameplayPanelDriver.cs:104-118`).
- Tests (`Documentation~/MVVM.md` "Testing"): a ViewModel is plain NUnit with fakes; a wiring test needs a PlayMode
  `UIDocument`. Doubles in `UIToolkit/Runtime/TestSupport/`: `FakeBindableView` (`UIToolkit/Runtime/TestSupport/FakeBindableView.cs:23`),
  `ViewBindingsAssertions.AssertReleased` (`UIToolkit/Runtime/TestSupport/ViewBindingsAssertions.cs:24`), `ScreenLifecycleRecorder`,
  `ScreenSubscriptionsAssertions`, `SpyViewModelSink` (`UIToolkit/Runtime/TestSupport/SpyViewModelSink.cs:15`). Leaks: `LiveCount` of the
  `ViewBindings` and of `ScreenSubscriptions` is zero after unbind / close.

## Two ways game state reaches UI

| Path | When | Example |
|---|---|---|
| ECS bridge system -> `IViewModelSink` -> ViewModel `Set` -> binding | the data is ECS component data each frame | HUD: `HudStateSystem` -> `HudBridgeSystem` -> `HudSink` -> `HudViewModel` (`ecs-and-async.md`) |
| VContainer service / `ITickable` driver -> ViewModel `Set` -> binding | the data lives in a service (netcode `WorldState`, inventory) | `GameplayPanelDriver` (`Assets/Scripts/DI/GameplayPanelDriver.cs:43,98`) |

A screen ViewModel may implement `IViewModelSink<TBoundary>` itself; `EcsAutoSinkBinder`
(`UIToolkit/Runtime/Ecs/EcsAutoSinkBinder.cs:37`) attaches the sinks of every activated screen. Do not create ECS
components only to feed UI, and do not read ECS from a ViewModel.

## VContainer

- **Scopes:** `GameLifetimeScope` (root, outlives scenes; networking, Nakama, content, DOTS,
  `Assets/Scripts/DI/GameLifetimeScope.cs:7-34`, registrations in `ClientRootInstaller.Install`,
  `Assets/Scripts/DI/ClientRootInstaller.cs:24-124`), `MainSceneScope` (`Assets/Scripts/DI/MainSceneScope.cs:6-13`; entry points
  `MainSessionDriver`, `GameplayPanelDriver` in `MainSceneInstaller.Install`, `Assets/Scripts/DI/MainSceneInstaller.cs:47,175-179`). Map: client-integration
  `references/composition.md`.
- **Lifetimes in use:** client Singleton, no Scoped/Transient in its own registrations; UIToolkit Singleton for flow services and
  `Scoped` screen ViewModels (`RegisterScreen<TViewModel, TView>`: `UIToolkit/Runtime/VContainer/ScreenFlowRegistration.cs:76,85`;
  client call `RegisterScreen` for the shop: `Assets/Scripts/DI/MainSceneInstaller.cs:74`). A new stateful service is a Singleton in the
  narrowest scope that outlives its users; a per-screen object is Scoped through `RegisterScreen`.
- **Scene objects** that a scene may lack are injected from a build callback
  (`RegisterBuildCallback` + `FindAnyObjectByType` + `container.Inject`, `Assets/Scripts/DI/ClientRootInstaller.cs:159-166`) - the
  one sanctioned lookup, at composition time only. `RegisterComponentInHierarchy` only where the component
  is guaranteed (`Assets/Scripts/Benchmark/Workload/BenchmarkLifetimeScope.cs:40`).
- **Entry points:** `IStartable` + owned CTS + `async UniTaskVoid ... .Forget()`, cancelled in `Dispose`
  (`MainSessionDriver.Start` / `RunAsync` / `Dispose`: `Assets/Scripts/DI/MainSessionDriver.cs:269,297-300,543,562-563`).
- **MessagePipe:** exactly one `RegisterMessagePipe()` (`Assets/Scripts/DI/DotsRegistration.cs:89-98`);
  new messages add a `RegisterMessageBroker<T>` there.
- **Never:** a static container or `LifetimeScope` cache (the client deleted its unused `DIExtensions` locator), `Resolve` from a MonoBehaviour's `Update`, injection into an ECS system (systems get
  managed state through singletons set by a bootstrap, `rpg-factory:unity-dots`).
