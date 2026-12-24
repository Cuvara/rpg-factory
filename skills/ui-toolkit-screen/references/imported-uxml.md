# Integrating connector output (imported UXML)

How a screen is built on top of a UXML that the UI Toolkit Connector for Figma wrote. Paths starting `UIToolkit/`
are the package repo at `v0.13.0`; the screen pattern is MVVM (`UIToolkit/Documentation~/MVVM.md`). The connector
facts below come from the real "Game Settings" import (connector `0.3.0-exp.1`, Unity 6000.3.9f1;
`docs/architecture/ui-figma-real-test.md` in the plugin). Re-check them on another connector version.

## What the connector output looks like

- **No `name` attributes.** The imported `GameSettings.uxml` carried zero `name=` attributes (typed node-id bindings,
  audit gap G4, are deferred). `Require<T>("name")` and the UXML codegen have nothing to bind to.
- **Controls carry classes from the component name:** `ui:Toggle class="toggle ..."`, `ui:Slider class="slider ..."`,
  `ui:DropdownField class="dropdown ..."`, `ui:Button class="button-close ..."`, `button-primary`, `button-secondary`.
  Labels and buttons carry their Figma text (`text="Close"`), controls carry no value range or choices.
- **The document links its sheets itself:** `<Style src="tokens.uss" />`, `<Style src="light.uss" />`,
  `<Style src="GameSettings.uss" />` at the top of the file.
- **The folder belongs to the connector.** A re-push rewrites it and may reorder elements. Never add names, classes
  or code there (never add names to the connector file); ScreenCreator refuses it as an output folder.

## Binding by type and order, once, in the View constructor

ScreenCreator with source "Existing UXML" still gives the ViewModel, the bound View and the test skeleton
(`ScreenCreatorPlan.Build`, `UIToolkit/Editor/ScreenCreator/ScreenCreatorPlan.cs:53`; `ExistingUxml` branch `:63-77`). The generated View queries
nothing and says to use `Require` once elements carry names (`EXISTING_VIEW`, `UIToolkit/Editor/ScreenCreator/ScreenCreatorTemplates.cs:244-262`);
for connector output query by type and document order, or by the component class, instead. The View's constructor
queries and holds the elements; `OnBind` declares the bindings (the same split as the sample's `ShopCardView`,
`UIToolkit/Samples~/FigmaImport/ShopCardScreen.cs:37`, which finds its controls by class):

```csharp
// Game-owned View over the connector's UXML. Lookups happen once; a changed shape fails loudly.
public sealed class GameSettingsView : BaseBindableView<GameSettingsViewModel>
{
    public const string AssetKey = "GameSettings";

    private readonly Toggle musicToggle;
    private readonly Toggle soundToggle;
    private readonly Slider volume;
    private readonly DropdownField quality;
    private readonly Button closeButton;
    private readonly Button applyButton;
    private readonly Button cancelButton;

    public GameSettingsView(VisualTreeAsset asset) : base(asset)
    {
        this.StretchToParent();
        var toggles = this.Root.Query<Toggle>().ToList();          // document order
        Expect(toggles.Count, 2, "Toggle");
        this.musicToggle = toggles[0];
        this.soundToggle = toggles[1];
        this.volume  = One<Slider>("slider");
        this.quality = One<DropdownField>("dropdown");
        this.closeButton  = One<Button>("button-close");
        this.applyButton  = One<Button>("button-primary");
        this.cancelButton = One<Button>("button-secondary");

        this.volume.lowValue = 0f; this.volume.highValue = 1f;        // the import sets no range
        this.quality.choices = new List<string>(QualitySettings.names); // the import sets no choices
    }

    protected override void OnBind(GameSettingsViewModel vm, ViewBindings b)
    {
        b.Value(this.volume, nameof(GameSettingsViewModel.Volume));       // TwoWay: input fields only
        b.Value(this.quality, nameof(GameSettingsViewModel.Quality));
        b.Value(this.musicToggle, nameof(GameSettingsViewModel.MusicOn));
        b.Value(this.soundToggle, nameof(GameSettingsViewModel.SoundOn));
        b.Command(this.applyButton, vm.Apply);                            // actions are commands
        b.Command(this.cancelButton, vm.Cancel);
        b.Command(this.closeButton, vm.Discard);
    }

    private T One<T>(string className) where T : VisualElement
    {
        var all = this.Root.Query<T>(className: className).ToList();
        Expect(all.Count, 1, $"{typeof(T).Name}.{className}");
        return all[0];
    }

    private static void Expect(int found, int expected, string what)
    {
        if (found != expected)
            throw new InvalidOperationException(
                $"GameSettings.uxml has {found} {what}, expected {expected}: the Figma frame changed; update this view.");
    }
}
```

- One control by class is `root.Q<Button>(className: "button-close")`; the `One` helper above queries all matches
  instead, so a duplicate fails as loudly as a missing one.
- Order is a contract with the designer: name it in the View (which toggle is first) and in a test.
- The exception names the element type and both counts, as `Require` does for names
  (`Require`, `UIToolkit/Runtime/Utilities/VisualElementQueryExtensions.cs:29-41`).
- When the screen needs names (codegen, many controls), wrap the import in a game-owned UXML outside the import
  folder, or wait for G4. Do not edit the connector file.
- Range and choices are presentation, so the View sets them; the ViewModel never sees a `Slider` or `DropdownField`.

## Settings: map controls to members that exist

`SettingsModel` at `v0.13.0` has `MasterVolume` (`UIToolkit/Runtime/Flow/SettingsModel.cs:23`), `MusicVolume` (`:26`),
`SfxVolume` (`:29`), `GraphicsQuality` (`:32`), `Fullscreen` (`:35`), `VSync` (`:38`) and `Language` (`:41`), with a
setter each (`SetMasterVolume`, `:68-74`), `Load` (`:44`), `Save` (`:56`), `Apply` (`:77`) and a `Changed` event (`:20`).
It has **no music or sound on/off flag**. Map a mute toggle to game-owned state (a game settings class that owns
the flag and applies it to its audio mixer), or to a volume the game decides on; never add members to the package
model from the client.

The ViewModel exposes one notifying property per control and one command per button. A TwoWay input writes the
property; the property's setter applies the change (`Set` with an `onChanged` callback), so the View holds no handler:

```csharp
public sealed class GameSettingsViewModel : BasePopupViewModel
{
    private readonly SettingsModel settings;       // registered by the host
    private readonly GameAudioSettings audio;      // game-owned: music/sound on/off
    private readonly ConfirmService confirm;       // wraps ConfirmDialog; the ViewModel holds no VisualElement
    private float volume;
    private string quality = string.Empty;
    private bool musicOn, soundOn;

    public GameSettingsViewModel(SettingsModel settings, GameAudioSettings audio, ConfirmService confirm)
    {
        this.settings = settings; this.audio = audio; this.confirm = confirm;
        this.Apply  = new UICommand(() => { this.settings.Apply(); this.settings.Save(); this.Close(); });
        this.Cancel = new UICommand(() => { this.settings.Load(); this.Close(); });
        this.Discard = this.AsyncCommand(this.DiscardAsync);       // cancelled by Lifetime
    }

    public UICommand Apply { get; }
    public UICommand Cancel { get; }
    public AsyncUICommand Discard { get; }

    [CreateProperty]
    public float Volume
    {
        get => this.volume;
        set => this.Set(ref this.volume, value, () => this.settings.SetMasterVolume(value));
    }

    [CreateProperty]
    public string Quality   // a quality name; the setter maps it to the index
    {
        get => this.quality;
        set => this.Set(ref this.quality, value, () => this.settings.SetGraphicsQuality(Array.IndexOf(QualitySettings.names, value)));
    }

    [CreateProperty]
    public bool MusicOn { get => this.musicOn; set => this.Set(ref this.musicOn, value, () => this.audio.MusicOn = value); }

    [CreateProperty]
    public bool SoundOn { get => this.soundOn; set => this.Set(ref this.soundOn, value, () => this.audio.SoundOn = value); }

    protected override UniTask OnInitializeAsync(ScreenSubscriptions subs, CancellationToken ct)
    {
        this.settings.Load();                                      // the View is already bound: values appear
        this.Volume = this.settings.MasterVolume;
        this.Quality = QualitySettings.names[this.settings.GraphicsQuality];
        this.MusicOn = this.audio.MusicOn;
        this.SoundOn = this.audio.SoundOn;
        return UniTask.CompletedTask;
    }

    private async UniTask DiscardAsync(CancellationToken ct)
    {
        var discard = await this.confirm.ConfirmAsync("Discard unsaved changes?", "Discard", "Keep editing", ct);
        if (ct.IsCancellationRequested || !discard) return;
        this.settings.Load();
        this.Close();
    }
}
```

- `GameAudioSettings` stands for whatever the game already owns, and `ConfirmService` for a game service like the
  sample's `FigmaSampleDialogs` (`UIToolkit/Samples~/FigmaImport/FigmaImportSampleScope.cs:90`); neither is a package
  type.
- `SetGraphicsQuality` clamps to 0-3 (`SetGraphicsQuality`, `UIToolkit/Runtime/Flow/SettingsModel.cs:71`) while
  `QualitySettings.names` comes from the project: check that the project defines four levels, or map the index.
- `ConfirmDialog.ShowAsync` returns `false` on cancel or a cancelled token (`ShowAsync`,
  `UIToolkit/Runtime/Flow/ConfirmDialog.cs:29-34`); the service parents it into the overlay layer
  (`RootUIOverlayElement`), as the Figma Import sample's `ConfirmAsync` does
  (`UIToolkit/Samples~/FigmaImport/FigmaImportSampleScope.cs:99-103`).
- Register the popup with `RegisterPopup<GameSettingsViewModel, GameSettingsView>(GameSettingsView.AssetKey)`
  (`RegisterPopup`, `UIToolkit/Runtime/VContainer/ScreenFlowRegistration.cs:103`), and register `SettingsModel` and the
  game-owned settings in the host scope.

## Light and dark

The connector UXML links `light.uss` itself, so switching the root's mode sheet alone leaves the open screen light.
Register every mode sheet once and attach the screen while it is open:

- `RegisterModeSheets` (`UIToolkit/Runtime/Theme/CuvaraThemeService.cs:76-88`) with both the light and the dark mode sheet.
- Attach the screen root: `b.Add(theme.AttachScreen(this.Root))` in the View's `OnBind` when the View holds the theme
  service (`AttachScreen`, `UIToolkit/Runtime/Theme/CuvaraThemeService.cs:109-116`); the bindings release the attachment on
  unbind. The view factory builds a View from its asset alone, so a game that cannot hand the theme service to the
  View attaches from its host, as the sample's `Track` does (`UIToolkit/Samples~/FigmaImport/FigmaModeSwitcher.cs:51`).
- How it works: `SyncScreen` (`UIToolkit/Runtime/Theme/CuvaraThemeService.cs:136-174`) walks the screen root's elements; on each element that links a registered
  mode sheet it puts the current mode sheet in place of the first one and drops any further one, keeping the sheet
  order (tokens, mode, screen). Without registered sheets or a current mode it does nothing (`knownModeSheets`, `:138`).
- Switch with `SetModeSheet` (`UIToolkit/Runtime/Theme/CuvaraThemeService.cs:92-106`); the attachment follows every later switch until it is disposed.
