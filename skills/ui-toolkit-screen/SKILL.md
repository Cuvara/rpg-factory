---
name: ui-toolkit-screen
description: How a screen or popup is built on com.cuvara.uitoolkit 0.13 in the Unity client (MVVM, the package's only screen pattern) - ScreenCreator (new or existing UXML), ViewModels, bound Views and ScreenSubscriptions, ScreenRegistry and VContainer RegisterScreen<TViewModel, TView>/RegisterPopup, IScreenNavigator push/pop/replace with ScreenOptions and Back, Require<T> and the opt-in UXML codegen, SettingsModel, ConfirmDialog, ToastService and the theme service. Use when implementing, integrating or analysing a UI Toolkit screen, popup or its theme wiring in IndieRPGMMOAdventure. Not for picking components (ui-component-selection), running the Figma connector (ui-figma-import), validation evidence (ui-validation), design artifacts (ui-ux) or changing the package itself (unity-package).
argument-hint: "[task]"
allowed-tools: Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/factory-context.sh:*), Bash(python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/pin-status.py:*)
---

# UI Toolkit screens on com.cuvara.uitoolkit 0.13

> **Prerequisite:** follow `rpg-factory:factory-core` for this task. If it has not run in this task yet, invoke it first. Honour the declared Factory mode: in `analyze`, `plan` and `review` apply this skill's workflow, rules and checklist to produce the analysis, plan or findings - change nothing; in `validate` only run and grade checks.

> **Supporting skill, never the owner:** invoke the lead (and co-leads) from the snapshot's routing line
> first - here `client-integration`, `unity-package`. If you have not, stop and invoke it now: rules, gates, validation and the
> report come only from it. This skill adds how the technology works; it decides nothing.

Task: $ARGUMENTS

Paths starting `UIToolkit/` are the package repo, cited at v0.13.0 on UIToolkit `origin/main` (the client pins
v0.12.0 until task client-pin-013); other paths are the client repo `IndieRPGMMOAdventure/`. Client layers, folders and the codegen CI: `rpg-factory:client-integration`
(its UI and HUD procedure); general UI Toolkit, VContainer and async rules: `rpg-factory:unity-client-tech`.

## Applies when / Not when

- **Applies:** writing or reviewing a ViewModel, a View, screen registration, a navigation call, theme or mode
  wiring, a `ScreenCreator` run, or mapping how an existing project's UI is built (analyze mode: read only).
- **Not when:** deciding which module, rules, checks or gates apply (`client-integration`, `unity-package`);
  choosing components (`rpg-factory:ui-component-selection`); importing from Figma
  (`rpg-factory:ui-figma-import`); grading the result (`rpg-factory:ui-validation`).

## Scope

Repos `client`, `uitoolkit`. Owns no module, contract or check. A missing package API is a `unity-package`
hand-off, never a client copy.

## Architecture

- **Rules first.** MVVM is the only screen pattern. The canonical rules (layers, lifecycle, binding rules, lists, ECS,
  testing) are `UIToolkit/Documentation~/MVVM.md`; types removed or renamed in 0.13 are in
  `UIToolkit/Documentation~/MIGRATION-0.13.md` "What was removed". Read both before writing a screen; this skill only
  adds where each piece lives and how the client uses it. A screen is two classes: a **ViewModel** (plain C#: state as
  notifying properties, actions as commands; never sees its View) and a **View** (the only layer that knows UI Toolkit).
- **Pin first.** Code against the tag the client pins (`python3 ${CLAUDE_PLUGIN_ROOT}/scripts/checks/pin-status.py`).
  MVVM exists since 0.12; the 0.13 names (`IUIToolkitScreen`, `RegisterScreen<TViewModel, TView>`) need a 0.13 pin, so on
  an older pin they are a `pin-bump` follow-up. The theme service, mode sheets and the ScreenCreator "Existing UXML"
  source arrived in 0.8.0 (`UIToolkit/Documentation~/MIGRATION-0.8.md` "Summary").
- **ScreenCreator** is `ScreenCreatorWizard.OpenWindow` (`UIToolkit/Editor/ScreenCreator/ScreenCreatorWizard.cs:41`),
  menu `Assets/Cuvara/Create Screen`, types Screen, Popup, Item. The file list comes from
  `ScreenCreatorPlan.Build` (`UIToolkit/Editor/ScreenCreator/ScreenCreatorPlan.cs:53`): `<Name>Screen.cs` holds the
  ViewModel and its bound View; with source `ExistingUxml` it writes only that file (`:63-77`); with `NewUxml` it adds
  `.uxml` and `.uss` (`:79-94`); both add a `ViewModelTests` file (`:101-103`). It refuses an output folder inside a
  connector import folder, `IsInsideConnectorImportFolder` (`UIToolkit/Editor/ScreenCreator/ScreenCreatorWizard.cs:193`),
  and never overwrites a file, `TryWriteFile` (`:231-237`). The existing-UXML view queries nothing: `EXISTING_VIEW`
  (`UIToolkit/Editor/ScreenCreator/ScreenCreatorTemplates.cs:244`) tells you to add `Require<T>` queries or enrol the
  UXML for codegen.
- **ViewModel:** `BaseScreenViewModel` (`UIToolkit/Runtime/Flow/BaseScreenViewModel.cs:40`), with a model variant
  `BaseScreenViewModel<TModel>` (`:171`); a popup derives `BasePopupViewModel` (`:193`), whose `Close` pops it (`:196`).
  It implements `IUIToolkitScreen` (`UIToolkit/Runtime/Flow/IUIToolkitScreen.cs:20`), the contract the navigator drives.
  `Nav` throws when read before the flow attached it (`UIToolkit/Runtime/Flow/BaseScreenViewModel.cs:53-54`); `Lifetime`
  (`:62`) is cancelled on close. Properties come from `BindableViewModel` (`UIToolkit/Runtime/ViewModel/BindableViewModel.cs:43`)
  with `Set` (`:65`) and `NotifyAlso` (`:97`) and `[CreateProperty]`; actions are `UICommand`
  (`UIToolkit/Runtime/ViewModel/UICommand.cs:56`) or `AsyncUICommand` (`UIToolkit/Runtime/ViewModel/AsyncUICommand.cs:23`);
  lists are `BindableList` (`UIToolkit/Runtime/ViewModel/BindableList.cs:63`) swapped with `ReplaceAll` (`:159`).
- **Lifecycle:** the View binds **before** `OnInitializeAsync` (`UIToolkit/Runtime/Flow/BaseScreenViewModel.cs:134`), so
  assign commands and `BindableList`s in the ViewModel constructor and expose them get-only. Then `OnActivate` (`:140`);
  Back goes to `OnBackRequested` (`:152`), return `true` to consume it. If `OnInitializeAsync` throws, the screen never
  reaches the stack. Full table: `MVVM.md` "Lifecycle".
- **View:** `BaseBindableView` (`UIToolkit/Runtime/View/BaseBindableView.cs:25`): query elements in the constructor, declare
  bindings in `OnBind` (`:107`). Its constructor takes only the `VisualTreeAsset`, the one signature the view factory
  looks up (`GetConstructor`, `UIToolkit/Runtime/View/UIToolkitViewFactory.cs:98`). Bindings: `Text` (`UIToolkit/Runtime/View/ViewBindings.cs:68`),
  `Value` (`:144`, TwoWay, input fields only), `Command` (`:155`), `Clicked` (`:190`, row views), `List` (`:232`),
  `Observe` (`:116`), `Add` (`:379`, releases a resource with the bindings). A row is a `BaseBindableItemView`
  (`UIToolkit/Runtime/Collections/BaseBindableItemView.cs:27`) over a row ViewModel.
- **Subscriptions:** a ViewModel hooks service events in `OnInitializeAsync` and releases them through
  `ScreenSubscriptions`: `AddAction` (`UIToolkit/Runtime/Flow/ScreenSubscriptions.cs:70`), `Add` for any `IDisposable`
  (`:51`); the flow disposes them in reverse order, `Dispose` (`:156-163`). `Clicked` (`:84`), `On<TEvent>` (`:94`) and
  `OnFirstGeometry` (`:119`) take elements, which a ViewModel never holds: the View does that work (`b.Clicked`, `b.On`).
- **Registration (VContainer):** `RegisterUIToolkit` (`UIToolkit/Runtime/VContainer/UIToolkitRegistration.cs:55`) registers
  `RootUIDocument` from the hierarchy, the view factory and `ICuvaraThemeService`. `RegisterScreenFlow`
  (`UIToolkit/Runtime/VContainer/ScreenFlowRegistration.cs:28-55`) adds the registry, scope factory and navigator.
  `RegisterScreen<TViewModel, TView>` (`:76`) registers the ViewModel `Scoped` (one screen, one scope) and the key in
  `ScreenRegistry`; `RegisterPopup` (`:103`) always adds `Modal`. A View whose ViewModel type does not match fails at
  container build with both type names (`RegisterScreen`, `:62-66`). One registration per ViewModel: `Register` throws on
  a second (`UIToolkit/Runtime/Flow/ScreenRegistry.cs:71-80`). The host also supplies an `IVisualTreeAssetLoader`
  (client: `AddressableAssetLoader`, `Assets/Scripts/UI/AddressableAssetLoader.cs:20`).
- **Navigation:** `IScreenNavigator` (`UIToolkit/Runtime/Flow/IScreenNavigator.cs:49`): `PushAsync` (`:73-76`, with or
  without a model), `ReplaceAsync` (`:79-82`), `PopAsync` (`:85`), `PopToRootAsync` (`:88`), `HandleBack` (`:108`);
  navigation is a command in the ViewModel, never a side effect of a binding. `ScreenOptions`
  (`UIToolkit/Runtime/Flow/ScreenOptions.cs:26-70`): `Modal`, `DimsBelow`, `CloseOnTapOutside`, `Retain`. Back:
  `BackNavigationSource.BackHandler` (`UIToolkit/Runtime/Input/BackNavigationSource.cs:72`) set to the navigator's
  `HandleBack` (`UIToolkit/Samples~/LoadingFlow/LoadingFlowSample.cs:544`).
- **Theme:** `ICuvaraThemeService` (`UIToolkit/Runtime/Theme/ICuvaraThemeService.cs:20-53`): `Apply`, `AddOverride`,
  `RegisterModeSheets`, `SetModeSheet`, `AttachScreen`. `RootUIDocument` serialises `applyTheme`
  (`UIToolkit/Runtime/Managers/RootUIDocument.cs:62`), `themeOverrides` (`:65`) and `themeModeSheet` (`:68`) and applies
  the theme when its layers resolve, `Apply` (`:176`). Tokens are the `--cuvara-*` variables in
  `UIToolkit/Runtime/Theme/Resources/CuvaraTheme.uss` (`UIToolkit/Documentation~/THEMING.md` "Tokens").
- **Views start invisible:** the base constructor calls `UpdateAlpha` with 0 (`UIToolkit/Runtime/View/BaseUIToolkitView.cs:52`);
  `Open` (`:72`) or `Show` (`:88`) reveals the view; `StretchToParent` (`:120`) fills the layer.

## Idioms

- **In-repo example:** `ShopViewModel` (`Assets/Scripts/UI/Shop/ShopViewModel.cs:28`) builds its commands in the
  constructor (`Buy`, `Assets/Scripts/UI/Shop/ShopViewModel.cs:47`), loads in `OnInitializeAsync` (`:75`) and exposes
  `BindableList`s (`Offers`, `:53`). `ShopView` (`Assets/Scripts/UI/Shop/ShopView.cs:15`) binds them in `OnBind` (`:35`):
  `List` of row views (`:38`) and `Command` for Close (`:40`). `ShopRowView` (`Assets/Scripts/UI/Shop/ShopRowView.cs:21`)
  is the row view (`OnBind`, `:40`).
- Typed queries: `Require` (`UIToolkit/Runtime/Utilities/VisualElementQueryExtensions.cs:29-41`) throws with the
  element name and type; keep `Q<T>` only for optional elements.
- UXML codegen is opt-in: enrol once with `Assets/Cuvara/Generate UXML Bindings`; `Generated/<Name>.uxml.g.cs`
  regenerates on save and is never hand-edited; the namespace comes from `.uxml-namespace`
  (`UIToolkit/Documentation~/UXML-CODEGEN.md` "Rules and conventions"). The View is a `partial` class that calls
  `AssignQueries` in its constructor: `HudView` (`Assets/Scripts/UI/Hud/HudView.cs:34`), `GameplayPanelView`
  (`AssignQueries`, `Assets/Scripts/UI/Gameplay/GameplayPanelView.cs:26`; generated half `Assets/Scripts/UI/Gameplay/Resources/Generated/GameplayPanelView.uxml.g.cs`).
- **ECS to UI:** a sink implements `IViewModelSink<T>` (`UIToolkit/Runtime/Ecs/IViewModelSink.cs:34`) and writes
  ViewModel properties in `Push` (`:39`). A HUD or panel is outside the navigator, so its sink is a separate adapter
  bound with `EcsSinkRegistration.Bind` (`UIToolkit/Runtime/Ecs/EcsSinkRegistration.cs:72`): client `HudSink`
  (`Assets/Scripts/UI/Hud/Ecs/HudSink.cs:23`) pushes a snapshot into `HudViewModel`
  (`Assets/Scripts/UI/Hud/HudViewModel.cs:28`), and `HudWorldBridge` binds it (`EcsSinkRegistration.Bind`,
  `Assets/Scripts/UI/Hud/Ecs/HudWorldBridge.cs:94`). `EcsAutoSinkBinder`
  (`UIToolkit/Runtime/Ecs/EcsAutoSinkBinder.cs:37`) is only for a navigator screen ViewModel that implements the sink
  itself: it attaches that sink when the screen activates. A panel outside the navigator (HUD, gameplay panel) is still
  a `BaseBindableView`; its host calls `Bind` (`UIToolkit/Runtime/View/BaseBindableView.cs:69`) and `Unbind` (`:82`). Wiring rules: `rpg-factory:client-integration` (`references/ui-hud.md`).
- Settings: `SettingsModel` (`UIToolkit/Runtime/Flow/SettingsModel.cs:9`) persists through PlayerPrefs, `Load`
  (`:44`) and `Save` (`:56`); `SetGraphicsQuality` clamps to 0-3 (`:71`); `Apply` pushes volume, quality,
  fullscreen and VSync to Unity (`:77-89`).
- Built-in dialogs: `ConfirmDialog.ShowAsync` (`UIToolkit/Runtime/Flow/ConfirmDialog.cs:29-34`) returns `false` on
  cancel or a cancelled token; `ToastService` (`UIToolkit/Runtime/Flow/ToastService.cs:33`) takes a parent element and
  `Show` (`:57`) a message, duration and `ToastType`. A ViewModel holds no `VisualElement`, so wrap the overlay
  parent in a service the ViewModel injects, as `FigmaSampleDialogs` does
  (`UIToolkit/Samples~/FigmaImport/FigmaImportSampleScope.cs:90`).
- **Connector output (imported UXML) has no `name` attributes:** the View's constructor queries by type and document
  order or by the component class (`root.Query<Toggle>().ToList()`, `root.Q<Button>(className: "button-close")`),
  once, and throws when a count changes (a re-push may reorder). Never add names to the connector file. View,
  settings mapping, `ConfirmDialog` and light/dark pattern: `references/imported-uxml.md`.
- An imported screen that links its own mode sheet stays on the current mode with `AttachScreen`. In a View that holds
  the theme service, `b.Add(theme.AttachScreen(this.Root))` in `OnBind` releases it with the bindings (`MVVM.md`
  "Binding rules"); the view factory builds a View from its asset alone, so the sample attaches from its host
  instead: `Track` (`UIToolkit/Samples~/FigmaImport/FigmaModeSwitcher.cs:51`) called as
  `modes.Track` (`UIToolkit/Samples~/FigmaImport/FigmaImportSampleBootstrap.cs:80`).

## Pitfalls

- **The client hand-wires its navigator.** `Assets/` registers neither `RegisterUIToolkit` nor `RegisterScreenFlow`:
  `MainSceneInstaller` builds the `ScreenNavigator` itself (`Assets/Scripts/DI/MainSceneInstaller.cs:49`) and registers
  the shop with `RegisterScreen<ShopViewModel, ShopView>` (`:54`); the gameplay panel builds its own `UIDocument`
  (`GameplayPanelDriver`, `Assets/Scripts/DI/GameplayPanelDriver.cs:43`). Changing the host is a wiring change the lead
  plans (client-integration's UI and HUD procedure, "A new screen"; `docs/HUD-BRIDGE.md` "Host decision").
- **A non-notifying binding source is polled every UI update.** Derive from `BindableViewModel`, route every mutable
  property through `Set`, put `[CreateProperty]` on every bound property and use `nameof` for every path
  (`MVVM.md` "The rules that are not negotiable").
- **TwoWay is for input fields only** (`b.Value`); a click is a command, never a TwoWay write-back.
- **Mode sheets inside imported screens win over the root.** Switching only the root leaves an open imported
  screen in the old mode unless it was attached (`UIToolkit/Documentation~/THEMING.md`, "Imported screens and
  their mode sheets").
- **Theme order:** `tokens.uss` must be in `themeOverrides` before the bridge sheet, or the bridge resolves
  nothing (`UIToolkit/Documentation~/THEMING.md`, "Overriding from a game: the bridge sheet").
- **Name clash:** a `StyleSheet` named `CuvaraTheme` in a game `Resources` folder can replace the package sheet
  (`UIToolkit/Documentation~/MIGRATION-0.8.md`, "1. Theme contract for the built-in UI").
- **Batchmode with compile errors never regenerates bindings** and still exits 0
  (`UIToolkit/Documentation~/UXML-CODEGEN.md`, "Known limitation").
- **`SettingsModel` has no music or sound on/off flag** - only volumes, `GraphicsQuality`, `Fullscreen`, `VSync`
  and `Language` (`UIToolkit/Runtime/Flow/SettingsModel.cs`); a mute toggle maps to game-owned state, never to an
  invented member.
- **Imported controls carry no range or choices:** set `Slider` range and `DropdownField` choices in code; the real
  "Game Settings" import carried neither (`references/imported-uxml.md`).
- **Legacy HUD pair:** `Assets/Scripts/UI/Hud/Currency/` still holds a pre-MVVM currency HUD awaiting migration; never
  copy it as a pattern.

## Testing

- A ViewModel is plain C#: construct it with fakes, execute commands, assert properties and list content with NUnit
  alone; drive lifecycle through a `ScreenNavigator` built from `Cuvara.UIToolkit.TestSupport` fakes. Assert leaks with
  `LiveCount` (`UIToolkit/Runtime/Flow/ScreenSubscriptions.cs:38`) and `AssertAllReleased`
  (`UIToolkit/Runtime/TestSupport/ScreenSubscriptionsAssertions.cs:27`) after `Dispose`, and with `AssertReleased`
  (`UIToolkit/Runtime/TestSupport/ViewBindingsAssertions.cs:24`) on a View's `Bindings`. A host that binds Views
  uses `FakeBindableView` (`UIToolkit/Runtime/TestSupport/FakeBindableView.cs:23`). ScreenCreator's skeleton asserts a
  property change (`X_NAMEViewModelTests`, `UIToolkit/Editor/ScreenCreator/ScreenCreatorTemplates.cs:406`).
- Client EditMode tests live in `Assets/Tests/Editor` (patterns `HudViewModelTests`,
  `Assets/Tests/Editor/HudViewModelTests.cs:12`, and `HudSinkTests`, `Assets/Tests/Editor/HudSinkTests.cs:14`); wiring
  to a live `UIDocument` is PlayMode (`HudViewBindingTests`, `Assets/Tests/Runtime/HudViewBindingTests.cs:26`). How to
  run one test: `rpg-factory:unity-client-tech` "Testing". Grading and evidence: `rpg-factory:ui-validation`.

## Tools

- `unity-mcp`: ScreenCreator and the codegen menu run in the open Editor, behind the lead's asset-edit gate;
  Console for compile errors. Down: HUMAN_REQUIRED with the menu path for the user.
- Symbol lookup: the lead's `lsp-csharp`, fallback `git -C UIToolkit grep` at the pinned tag.
