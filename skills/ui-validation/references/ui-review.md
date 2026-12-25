# UI review checklist

Applied by `/rpg-factory:ui-review`, by factory-core step 11 when `ui-validation` is in `routing.tech`, and
by any review of a UI Toolkit change in the client. Each line is a yes/no question; a "no" is a finding with
the file and line. Paths starting `UIToolkit/` are the package repo at the tag the client pins; others are
`IndieRPGMMOAdventure/`. Every fact below was checked against UIToolkit `v0.13.0` on 2026-12-25. The screen
pattern is MVVM and nothing else (`UIToolkit/Documentation~/MVVM.md`).
A diff that adds a presenter is a finding and never passes review; the same holds for an `IXxxView` interface.

## 1. References

- Every `<Style src>` and `<Template src>` in the changed `.uxml` resolves to a committed file (validator codes
  `FIG050`, `FIG051` for import folders; `UIToolkit/Documentation~/FIGMA-VALIDATION.md` "Rules").
- Every USS `url()` and `@import` resolves (`FIG040`); `project://database/Packages/...` is left to the
  package manager.
- New assets have their `.meta` files; no file was written inside a connector import folder (a folder holding
  `.figma-manifest.json`) except by the connector.

## 2. Bindings

- Each `Require<T>("name")` names an element that exists in the UXML with that type
  (`UIToolkit/Runtime/Utilities/VisualElementQueryExtensions.cs`).
- An enrolled UXML and its `Generated/<Name>.uxml.g.cs` change in the same commit; the generated file is not
  hand-edited; the namespace matches `.uxml-namespace` (`UIToolkit/Documentation~/UXML-CODEGEN.md`).
- No element name PascalCases to the class name, and no two names collide (codegen hard failures, same page,
  "Rules and conventions").
- Connector output (no `name` attributes): the game-owned view binds by type, document order or component class,
  once, and throws with the expected and found counts when the shape changes; nothing was added to the connector
  file. A PlayMode test clones the real imported UXML, builds the view and asserts every bound control; its result
  file is the evidence, re-run after each re-push (`skills/ui-toolkit-screen/references/imported-uxml.md`).
- **No non-notifying binding source.** Every bound source derives from `BindableViewModel` and every mutable
  bound property goes through `Set` (`UIToolkit/Runtime/ViewModel/BindableViewModel.cs:65`); a derived property
  calls `NotifyAlso`. Evidence: the ViewModel's NUnit test sets the property and asserts the notification.
- **`[CreateProperty]` on every bound property** (a TwoWay target also has a public setter), and every path is
  `nameof(...)`. A string `data-source-path` in a UXML `<Bindings>` block is a finding
  (`UIToolkit/Documentation~/MVVM.md` "The rules that are not negotiable", rules 2 and 3). Evidence: diff grep
  of the changed `.uxml` for `data-source-path`.
- **TwoWay only on input fields.** `b.Value` takes only a `BaseField<T>` (`Value` in
  `UIToolkit/Runtime/View/ViewBindings.cs:144`); behaviour never flows back through a binding. A click, a
  toggle that triggers work or a navigation done through a binding is a finding. Evidence: read of `OnBind`.
- **Actions go through commands.** A button is bound with `b.Command` to a `UICommand` or `AsyncUICommand`
  (`Command` in `UIToolkit/Runtime/View/ViewBindings.cs:155`); a row button uses `b.Clicked` that calls a parent
  command (`Clicked` in `UIToolkit/Runtime/View/ViewBindings.cs:190`). A `CanExecute` predicate that reads a
  property has `RaiseCanExecuteChanged()` in that property's setter; navigation (`Nav.PushAsync`, `Nav.PopAsync`) runs
  only from a command in the ViewModel, never as a side effect of a binding. Evidence: ViewModel NUnit test that flips the
  input and asserts `CanExecute`.
- **No UI Toolkit type above the View.** The ViewModel and row ViewModels name no `VisualElement`,
  `DataBinding`, `StyleLength` or `DisplayStyle`; converters live in `OnBind`
  (`UIToolkit/Documentation~/MVVM.md`, rule 5). Evidence: grep of the ViewModel files for those type names
  (`INotifyBindablePropertyChanged` is the one allowed UI Toolkit namespace type).

## 3. Lifecycle

- Subscriptions the ViewModel takes in `OnInitializeAsync` are added to the `ScreenSubscriptions` it is handed
  (`AddAction`, `Add`); none is a bare `+=` that outlives the screen
  (`UIToolkit/Runtime/Flow/ScreenSubscriptions.cs`). The View's handlers go through `b.Clicked`, `b.On<TEvent>`
  and `b.Observe`, never a bare `+=`.
- **Every View binding is released on unbind.** An element-bound resource (an imported screen's
  `theme.AttachScreen(this.Root)`, a motion handle) is registered with `b.Add`
  (`Add` in `UIToolkit/Runtime/View/ViewBindings.cs:379`); the imported-screen mode sheet is attached that way.
- Async work in `OnInitializeAsync` honours its `CancellationToken` (or `Lifetime`); a dialog awaited there passes
  it on (`OnInitializeAsync` in `UIToolkit/Runtime/Flow/BaseScreenViewModel.cs:134`).
- The ViewModel and its commands hold no `UIDocument` or `VisualElement` field; it never sees its View
  (`UIToolkit/Documentation~/MVVM.md` "Layers").
- **A test asserts the release:** `view.Bindings.LiveCount == 0` and `ScreenSubscriptions.LiveCount == 0` after
  unbind or close, or `ViewBindingsAssertions.AssertReleased(view.Bindings)`
  (`AssertReleased` in `UIToolkit/Runtime/TestSupport/ViewBindingsAssertions.cs:24`; `LiveCount` in
  `UIToolkit/Runtime/Flow/ScreenSubscriptions.cs:38`). A retained screen (`ScreenOptions.Retain`) stays bound while hidden and is
  unbound and rebound on reopen; the assertion runs after its final close.

## 4. Theme (light and dark)

- Colours come from `--cuvara-*` or the game's tokens; a literal colour where a token exists is a finding
  (`FIG020` counts them in import folders).
- `RootUIDocument.themeOverrides` lists `tokens.uss` before the bridge sheet; the bridge holds aliases only
  (`UIToolkit/Documentation~/THEMING.md`, "Overriding from a game: the bridge sheet").
- Every mode sheet the game uses is registered (`RegisterModeSheets`) before a mode switch.
- Evidence: one screenshot per mode with the built-in dialog or toast visible when the screen uses them.

## 5. Responsive

- The screen's `PanelSettings` asset states its scale mode and reference resolution; nothing writes the shared
  asset at runtime (`UIToolkit/Runtime/Utilities/PanelScaleRatio.cs`, `CloneSettings`).
- Full-screen layouts that reach the screen edge sit inside `SafeAreaElement` on mobile targets
  (`UIToolkit/Runtime/Utilities/SafeAreaElement.cs`).
- Evidence: screenshots at two aspect ratios, one at or above 16:9 and one below (portrait too when the
  target is mobile), with the resolutions named.

## 6. Runtime

- In Play Mode the screen opens without an exception and the Console has no new error or warning.
- Every interactive control responds (click, Back through `BackNavigationSource`, close).
- No `SetActive` toggling and no second navigation system (`docs/UI-ARCHITECTURE.md`, "Navigation").

## 7. Tests and evidence

- EditMode and PlayMode counts per mode (`tests-run` or `results.xml`); zero executed is FAIL.
- ViewModel tests are plain NUnit (no panel, no element); wiring tests (does a `Set` reach the element, does a
  field write back, does a click run the command) are PlayMode `[UnityTest]` on a live `UIDocument`, because
  bindings apply only in a panel's update loop (`UIToolkit/Documentation~/MVVM.md` "Testing"). A wiring claim
  backed only by an EditMode test is NOT_RUN, not PASS.
- Drift CLI exit code and summary line for enrolled UXML; validator JSON for each import folder.
- Each claim in the report names its artifact. Anything without one is NOT_RUN, HUMAN_REQUIRED or
  NOT_AVAILABLE, never PASS.
