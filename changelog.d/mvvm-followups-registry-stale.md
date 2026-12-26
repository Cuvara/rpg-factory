### Fixed

- **Registry references.** Removed the obsolete GameFoundation and ThirdPartyServices client submodule entry and pointed UIToolkit at its MVVM documentation.
- **Removed package routing.** Updated the client integration scope and repository notes to match the removed submodules; resolver coverage now requires both removed package paths to use the client repository fallback and the obsolete module to remain absent.
- **Pipeline documentation.** Reworded the unavailable Orca CLI note so the installed command checker does not treat prose as an `orca` command.
