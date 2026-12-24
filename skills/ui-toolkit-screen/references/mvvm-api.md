# MVVM screen API: where each piece lives

Cited detail behind `skills/ui-toolkit-screen/SKILL.md` "Architecture". Paths starting `UIToolkit/` are the package repo at
`v0.13.0` on UIToolkit `origin/main`; other paths are the client repo `IndieRPGMMOAdventure/`. The rules are
`UIToolkit/Documentation~/MVVM.md`; read it first.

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
  `HandleBack` (`UIToolkit/Samples~/LoadingFlow/LoadingFlowSample.cs:485`).
