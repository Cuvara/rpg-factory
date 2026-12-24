### Changed

- **UI skills.** `ui-toolkit-screen`, `ui-validation`, `ui-component-selection`, `ui-figma-import`, `client-integration`, `unity-client-tech` and `unity-dots` teach MVVM on `com.cuvara.uitoolkit` 0.13 only (`Documentation~/MVVM.md`). Presenter templates and `IXxxView` advice are removed; MVP is dropped.
- **UI validation.** `ui-validation` gains MVVM review checks: notifying binding sources only, TwoWay bindings only on input fields, actions through commands, and every View binding released on Unbind.
- **Registry.** The `ui` domain summary for screen implementation names MVVM and uitoolkit 0.13 instead of presenters and 0.8.
- **Server skill citations.** Citation drift in `dotnet-gameserver`, `go-backend`, `measure`, `netcode-client`, `server-realtime` and `server-services` is fixed against the current integration branches.
- **UI planner data.** `scripts/ui/data/screen-recipes.json`, `intents.json` and `scripts/ui/ui_catalog.py` name the 0.13 MVVM building blocks (`BaseScreenViewModel`, `BasePopupViewModel`, `BaseBindableView`, `BaseBindableItemView`, `BindableViewModel`, `ViewBindings`, `BindableList`, `IViewModelSink`, `EcsAutoSinkBinder`) instead of presenter types. At a pin without them the planner reports the screen container missing. Tests are updated.
