### Fixed

- **Skills.** `unity-dots` describes how the view registry singleton is published and read since UnityDots 762fd74:
  `DotsViewBootstrap.Install` adds the unmanaged `EntityViewRegistryReference` component whose holder comes from
  `DotsManagedReferences.Create`, instead of a managed singleton component. Three moved `path:line` citations
  (`netcode-client` `LocalPredictionSystem.cs`, `unity-dots` `MinimapDataSystem.cs` and `ViewOverlaySystem.cs`) point
  at their anchors again.
- **Skills.** `unity-package` `packages.md` lists the current dependencies of Netcode, UnityDots and UIToolkit (Entities
  6.6.0, Burst 2.0.0, Collections 6.6.0, Mathematics 1.4.0, UniTask 2.5.11, VContainer 1.18.0) and the packages the
  UIToolkit test job installs (Entities 6.6.0, Input System 1.20.1).
