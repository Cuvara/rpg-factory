### Fixed

- **Workspace.** `default_workspace()` converts an `RPG_FACTORY_WORKSPACE` value to the native form too, as it already
  did for the registry default. Windows Python started without Git Bash's argument and environment conversion (from
  PowerShell, Orca, or with `MSYS_NO_PATHCONV=1`) received a Git Bash spelling such as `/c/Workspaces/UnityIndie`
  literally, and native git then failed on `git -C /c/Workspaces/UnityIndie/<repo>` while `C:/Workspaces/...` worked.
