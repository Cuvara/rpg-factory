#!/usr/bin/env python3
"""Conservative, project-local Unity asmdef compile fallback (not a Unity build).

Use --help for the CLI. Resolution emits JSON with --resolve-only; diagnostics go
to stderr. No project files are written. Compiler output lives below Factory's
scratch/state roots. Package ownership is checked even for --reference.
Legacy Unity.Properties and Unity.Properties.Reflection asmdef references can
resolve to the selected Editor's UnityEngine.PropertiesModule.dll. They never
authorize stale package DLLs; Bee metadata must select that engine module too.
Named asmdef plugin dependencies require PluginImporter metadata and a reachable
locked package in this project's PackageCache or embedded Packages directory.
Bee references may also use framework assemblies from the selected Editor's
UnityReferenceAssemblies directory.
An asmdef reference that no asmdef carries (a legacy name such as Unity.ugui) is
an alias only when it equals a locked package name without the com. prefix and
the owner's own Bee metadata selects assemblies of that package; it then means
exactly those assemblies. asmdef versionDefines become symbols for the selected
asmdef from the project's locked package versions (never hard-coded).
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
from urllib.parse import unquote

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))
import fstate  # noqa: E402


class ResolutionError(Exception):
    """Missing or ambiguous project-local compilation evidence."""


def read_json(path: Path) -> dict:
    try:
        value = json.loads(path.read_text(encoding="utf-8-sig"))
        if not isinstance(value, dict):
            raise ValueError("expected a JSON object")
        return value
    except (OSError, ValueError) as exc:
        raise ResolutionError(f"Cannot read {path}: {exc}") from exc


def inside(path: Path, root: Path) -> bool:
    return path.resolve().is_relative_to(root.resolve())


def test_assembly(data: dict, path: Path, root: Path) -> bool:
    return ("TestAssemblies" in data.get("optionalUnityReferences", [])
            or "UNITY_INCLUDE_TESTS" in data.get("defineConstraints", [])
            or any(p.lower() in ("tests", "tests~") for p in path.relative_to(root).parts))


def parse_version(text: str) -> tuple[int, int, int, int] | None:
    """Return (major, minor, patch, release) where release 0 marks a prerelease."""
    match = re.fullmatch(r"(\d+)(?:\.(\d+))?(?:\.(\d+))?(-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?", text.strip())
    if not match:
        return None
    return (int(match[1]), int(match[2] or 0), int(match[3] or 0), 0 if match[4] else 1)


def version_in_range(version: str, expression: str) -> bool:
    """Unity versionDefines expression: empty, a minimum, [exact], or an interval."""
    expression = expression.strip()
    current = parse_version(version)
    if current is None:
        raise ResolutionError(f"Cannot compare package version {version!r}")
    if not expression:
        return True
    bracket = re.fullmatch(r"([\[(])\s*([^,\])\[(]*?)\s*(?:(,)\s*([^,\])\[(]*?)\s*)?([\])])", expression)
    if not bracket:
        minimum = parse_version(expression)
        if minimum is None:
            raise ResolutionError(f"Unsupported versionDefines expression {expression!r}")
        return current >= minimum
    low_open, low, comma, high, high_open = bracket.groups()
    if not comma:
        exact = parse_version(low)
        if exact is None or (low_open, high_open) != ("[", "]"):
            raise ResolutionError(f"Unsupported versionDefines expression {expression!r}")
        return current == exact
    for bound in (low, high):
        if bound and parse_version(bound) is None:
            raise ResolutionError(f"Unsupported versionDefines expression {expression!r}")
    if low and (current < parse_version(low) or (low_open == "(" and current == parse_version(low))):
        return False
    return not (high and (current > parse_version(high) or (high_open == ")" and current == parse_version(high))))


class Project:
    def __init__(self, root: Path, editor: Path | None = None):
        self.root = root.resolve()
        self.library = self.root / "Library"
        for relative in ("Packages/manifest.json", "Packages/packages-lock.json", "Assets"):
            if not inside(self.root / relative, self.root):
                raise ResolutionError(f"{relative} points outside the selected project")
        self.manifest = read_json(self.root / "Packages/manifest.json").get("dependencies", {})
        self.lock = read_json(self.root / "Packages/packages-lock.json").get("dependencies", {})
        if not isinstance(self.manifest, dict) or not isinstance(self.lock, dict):
            raise ResolutionError("manifest and lock dependencies must be objects")
        if not self.library.is_dir() or not inside(self.library, self.root):
            raise ResolutionError(
                f"{self.root} has no project-local Library. Open this exact project in Unity "
                "to resolve packages and compile references; linked worktrees must initialize "
                "their own Library. Another checkout's Library is never used (nor a symlink to it).")
        self.editor = editor
        self.packages: dict[str, Path] = {}
        self.assemblies: dict[str, tuple[Path, dict]] = {}
        self.assembly_roots: dict[str, Path] = {}
        self.guids: dict[str, str] = {}
        self.precompiled: dict[str, list[Path]] = {}
        self.package_plugins: dict[str, list[Path]] = {}
        self.plugin_guids: dict[str, list[Path]] = {}
        self.reachable: set[str] = set()
        self._packages()
        self._index()

    def _packages(self):
        pending = list(self.manifest)
        while pending:
            name = pending.pop()
            if name in self.reachable:
                continue
            self.reachable.add(name)
            entry = self.lock.get(name)
            if not isinstance(entry, dict):
                raise ResolutionError(f"Package {name} is reachable from manifest but absent from lock")
            if name in self.manifest and entry.get("source") != "embedded":
                if self.manifest[name] != entry.get("version"):
                    raise ResolutionError(f"Manifest/lock mismatch for {name}; resolve this project in Unity")
            deps = entry.get("dependencies", {})
            if not isinstance(deps, dict):
                raise ResolutionError(f"Invalid dependency graph for {name}")
            pending.extend(deps)

        cache = self.library / "PackageCache"
        if cache.exists() and not inside(cache, self.root):
            raise ResolutionError("PackageCache must belong to the selected project")
        resolution = self._resolution_metadata()
        for name in sorted(self.reachable):
            if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*", name):
                raise ResolutionError(f"Invalid package name: {name}")
            entry = self.lock[name]
            version = str(entry.get("version", ""))
            embedded = self.root / "Packages" / name
            if embedded.is_dir():
                if not inside(embedded, self.root):
                    raise ResolutionError(f"Embedded package {name} points outside the selected project")
                self._accept_package(name, embedded)
                continue
            if entry.get("source") in ("local", "embedded") or version.startswith("file:"):
                # A file: dependency is explicit project metadata, not a checkout fallback.
                if not version.startswith("file:"):
                    raise ResolutionError(f"Embedded package {name} is missing from {embedded}")
                local = Path(unquote(version[5:]))
                local = local if local.is_absolute() else self.root / "Packages" / local
                self._accept_package(name, local.resolve())
                continue
            source = entry.get("source")
            if source not in ("builtin", "registry", "git"):
                raise ResolutionError(f"Unsupported package source {source!r} for {name}")
            if resolution is not None:
                resolved = self._package_resolution(name, version, source, cache, resolution)
                if resolved is not None:
                    self._accept_package(name, resolved)
                continue  # A present mapping is authoritative, including source-less modules.
            if source == "builtin":
                if self.editor:
                    builtin = self.editor / "Resources/PackageManager/BuiltInPackages" / name
                    if builtin.is_dir():
                        if not inside(builtin, self.editor):
                            raise ResolutionError(f"Builtin package {name} escapes the selected Editor")
                        self._accept_package(name, builtin, version)
                        continue
            candidates = []
            for path in sorted(cache.glob(f"{name}@*")):
                if not path.is_dir() or not inside(path, self.root):
                    continue
                metadata = read_json(path / "package.json")
                if metadata.get("name") != name:
                    continue
                if source == "git":
                    # Older Unity versions used commit prefixes. Only use that
                    # provenance when no projectResolution.json exists.
                    suffix = path.name[len(name) + 1:]
                    digest = str(entry.get("hash", ""))
                    matches = (len(suffix) >= 12 and bool(re.fullmatch(r"[0-9a-fA-F]+", suffix))
                               and digest.lower().startswith(suffix.lower()))
                else:
                    # Legacy registry/builtin caches need an unambiguous locked
                    # package.json version when resolution metadata is absent.
                    matches = metadata.get("version") == version
                if matches:
                    candidates.append(path)
            if not candidates and source == "builtin" and name.startswith("com.unity.modules."):
                continue  # Engine-only modules can have no package source directory.
            if len(candidates) != 1:
                raise ResolutionError(
                    f"Package {name} locked to {version} has {len(candidates)} exact cache matches "
                    f"in {cache}; resolve packages in this project (no other checkout is searched)")
            self._accept_package(name, candidates[0])

    def _resolution_metadata(self) -> dict | None:
        """Read only the selected project's package-resolution context.

        Present but stale/malformed metadata must never enable a legacy fallback.
        """
        resolution_path = self.library / "PackageManager/projectResolution.json"
        if not inside(resolution_path, self.root):
            raise ResolutionError("Package resolution metadata points outside the selected project")
        if not resolution_path.exists() and not resolution_path.is_symlink():
            return None
        resolution = read_json(resolution_path)
        context = resolution.get("context")
        project_path = context.get("projectPath") if isinstance(context, dict) else None
        if (not isinstance(project_path, str) or not Path(project_path).is_absolute()
                or not inside(Path(project_path), self.root)
                or Path(project_path).resolve() not in (self.root, (self.root / "Packages").resolve())):
            raise ResolutionError("Package resolution context projectPath does not identify the selected project")
        version_file = self.root / "ProjectSettings/ProjectVersion.txt"
        if "unityVersion" in context and version_file.is_file():
            match = re.search(r"^m_EditorVersion:\s*(\S+)", version_file.read_text(encoding="utf-8-sig"), re.M)
            if not match or context["unityVersion"] != match[1]:
                raise ResolutionError("Package resolution context unityVersion does not match ProjectVersion")
        if not isinstance(resolution.get("outputs"), dict):
            raise ResolutionError("Package resolution outputs must be an object")
        return resolution

    def _package_resolution(self, name: str, version: str, source: str,
                            cache: Path, resolution: dict) -> Path | None:
        """Bind a reachable lock entry to one current package source root.

        Unity 6 extracts builtins as well as registry/git packages into this
        project's cache. Never also index the older Editor copy of a mapped builtin.
        """
        label = f"{source.capitalize()} resolution"
        outputs = resolution.get("outputs")
        key = f"{name}@{version}"
        if not isinstance(outputs.get(key), dict):
            raise ResolutionError(f"{label} has no mapping for locked package {key}")
        related = [record for output_key, record in outputs.items()
                   if output_key.startswith(name + "@")
                   or (isinstance(record, dict) and record.get("name") == name)]
        if len(related) != 1:
            raise ResolutionError(f"Ambiguous {source} resolution mappings for {name}")
        record = outputs[key]
        if record.get("name") != name or record.get("source") != source:
            raise ResolutionError(f"{label} name/source mismatch for {name}")
        semantic_version = record.get("version")
        if (not isinstance(semantic_version, str)
                or not re.fullmatch(r"\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?", semantic_version)
                or (source != "git" and semantic_version != version)):
            raise ResolutionError(f"{label} package.json identity/version mismatch for {name}")
        resolved_path = record.get("resolvedPath")
        if not isinstance(resolved_path, str) or not Path(resolved_path).is_absolute():
            raise ResolutionError(f"{label} needs an absolute resolvedPath for {name}")
        path = Path(resolved_path).resolve()
        cached = (inside(path, self.root) and path.parent == cache.resolve()
                  and (path.name == name or path.name.startswith(name + "@")))
        builtin_root = self.editor / "Resources/PackageManager/BuiltInPackages" if self.editor else None
        editor_builtin = (source == "builtin" and builtin_root is not None and path.name == name
                          and path.parent == builtin_root.resolve() and inside(path, self.editor))
        if not cached and not editor_builtin:
            raise ResolutionError(f"{label} path is not this project's PackageCache "
                                  f"or the selected Editor builtin root for {name}")
        fingerprint = record.get("fingerprint")
        module = source == "builtin" and name.startswith("com.unity.modules.")
        if cached and path.name != name:
            suffix = path.name[len(name) + 1:]
            if (not isinstance(fingerprint, str) or not re.fullmatch(r"[0-9a-fA-F]{12,64}", fingerprint)
                    or not re.fullmatch(r"[0-9a-fA-F]{12,64}", suffix)
                    or not fingerprint.lower().startswith(suffix.lower())):
                raise ResolutionError(f"{label} fingerprint mismatch for {name}")
        elif (not editor_builtin and not module) or fingerprint not in (None, ""):
            raise ResolutionError(f"{label} fingerprint mismatch for {name}")
        if not path.is_dir():
            if module and path.name == name and not Path(resolved_path).is_symlink() and not path.exists():
                return None  # Engine DLLs come from the selected Editor's framework roots.
            raise ResolutionError(f"{label} path is not this project's PackageCache "
                                  f"or an existing selected Editor builtin root for {name}")
        if not inside(path / "package.json", path):
            raise ResolutionError(f"Package metadata escapes package root: {path}")
        metadata = read_json(path / "package.json")
        if metadata.get("name") != name or metadata.get("version") != semantic_version:
            raise ResolutionError(f"{label} package.json identity/version mismatch for {name}")
        return path

    def _accept_package(self, name: str, path: Path, version: str | None = None):
        if not inside(path / "package.json", path):
            raise ResolutionError(f"Package metadata escapes package root: {path}")
        metadata = read_json(path / "package.json")
        if metadata.get("name") != name:
            raise ResolutionError(f"Package identity mismatch: {name} at {path}")
        if version is not None and metadata.get("version") != version:
            raise ResolutionError(f"Package version mismatch: {name} locked to {version} at {path}")
        self.packages[name] = path.resolve()

    def _index(self):
        roots = [self.root / "Assets", *self.packages.values()]
        for root in roots:
            if not root.is_dir():
                continue
            for path in sorted(root.rglob("*")):
                if path.suffix not in (".asmdef", ".dll") or not path.is_file():
                    continue
                # Samples~ and Documentation~ are not imported by Unity.
                if any(p.endswith("~") or p.startswith(".") for p in path.relative_to(root).parts):
                    continue
                if not inside(path, root):
                    raise ResolutionError(f"Source or plugin escapes its authorized root: {path}")
                if path.suffix == ".dll":
                    key = path.name.lower()
                    # Importer-selected Bee references can disambiguate platform
                    # variants. Irrelevant duplicates must not break indexing.
                    self.precompiled.setdefault(key, []).append(path.resolve())
                    # Named asmdef dependencies may refer to a precompiled
                    # plugin. Require importer metadata and a locked package
                    # under this project's cache or embedded Packages folder.
                    meta = Path(str(path) + ".meta")
                    package_root = root != self.root / "Assets" and any(
                        inside(root, allowed) for allowed in
                        (self.library / "PackageCache", self.root / "Packages"))
                    if package_root and meta.is_file() and inside(meta, root):
                        contents = meta.read_text(encoding="utf-8-sig")
                        guid = re.search(r"^guid:\s*([0-9a-fA-F]{32})\s*$", contents, re.M)
                        if guid and re.search(r"^PluginImporter:\s*$", contents, re.M):
                            plugin = path.resolve()
                            self.package_plugins.setdefault(path.stem.lower(), []).append(plugin)
                            self.plugin_guids.setdefault(guid[1].lower(), []).append(plugin)
                    continue
                data = read_json(path)
                name = data.get("name")
                if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*", name):
                    raise ResolutionError(f"Invalid asmdef name in {path}")
                if name in self.assemblies:
                    raise ResolutionError(f"Ambiguous asmdef name {name}")
                self.assemblies[name] = (path.resolve(), data)
                self.assembly_roots[name] = root.resolve()
                meta = Path(str(path) + ".meta")
                if meta.is_file():
                    match = re.search(r"^guid:\s*([0-9a-fA-F]+)\s*$", meta.read_text(encoding="utf-8-sig"), re.M)
                    if match:
                        guid = match[1].lower()
                        if guid in self.guids:
                            raise ResolutionError(f"Duplicate asmdef GUID {guid}")
                        self.guids[guid] = name

    def assembly_name(self, reference: str) -> str:
        if reference.startswith("GUID:"):
            guid = reference[5:].lower()
            if guid not in self.guids:
                raise ResolutionError(f"Unknown or removed-package asmdef reference {reference}")
            return self.guids[guid]
        if reference not in self.assemblies:
            raise ResolutionError(f"Unknown or removed-package assembly {reference}; not authorized by this project")
        return reference

    def engine_reference(self, reference: str) -> Path | None:
        """Resolve verified engine names, never arbitrary Unity.* package names.

        Unity 6000.6's Managed/UnityEngine/UnityEngine.PropertiesModule contains
        both the Properties API and its reflected property-bag implementation.
        UnityEditor.PropertiesModule (also under Managed/UnityEngine) contains
        editor initialization, not the implementation of Properties.Reflection.
        Engine module assemblies (UnityEngine.*Module, UnityEditor.*Module, for
        example UnityEngine.UIElementsModule named by the uGUI asmdef) have no
        asmdef; each resolves to its DLL in the selected Editor's Managed/UnityEngine.
        A current project/package asmdef takes precedence over any of these names.
        Keep assembly_name strict: Library outputs still require asmdef ownership.
        """
        module = re.fullmatch(r"Unity(?:Engine|Editor)\.[A-Za-z0-9]+Module", reference) is not None
        if reference in self.assemblies or not (module or reference in (
                "UnityEngine", "Unity.Properties", "Unity.Properties.Reflection")):
            return None
        if self.editor is None:
            raise ResolutionError(f"Engine alias {reference} requires the selected Unity Editor")
        if module or reference == "UnityEngine":
            filename = reference + ".dll"
        else:
            filename = "UnityEngine.PropertiesModule.dll"
        path = self.editor / "Managed/UnityEngine" / filename
        if not path.is_file() or not inside(path, self.editor):
            if module:
                return None  # Not an engine module of this Editor: stays an unknown assembly.
            raise ResolutionError(f"Missing selected Editor engine module for {reference}: {path}")
        return path.resolve()

    def package_version(self, name: str) -> str | None:
        """Version of a reachable locked package, from its package.json when it has a source root."""
        if name not in self.reachable:
            return None
        if name in self.packages:
            version = read_json(self.packages[name] / "package.json").get("version")
            if isinstance(version, str):
                return version
        version = self.lock.get(name, {}).get("version")
        return version if isinstance(version, str) and parse_version(version) else None

    def version_defines(self, data: dict) -> set[str]:
        """Symbols from the selected asmdef's versionDefines, derived from this project's locked packages."""
        symbols: set[str] = set()
        for entry in data.get("versionDefines", []):
            if not isinstance(entry, dict) or not all(isinstance(entry.get(key), str) for key in ("name", "define")):
                raise ResolutionError("Invalid versionDefines entry")
            version = self.package_version(entry["name"])
            if version is not None and version_in_range(version, entry.get("expression", "")):
                symbols.add(entry["define"])
        return symbols

    def package_alias(self, reference: str, owner_references: set[Path]) -> list[str] | None:
        """Resolve an asmdef reference name no asmdef carries (for example Unity.ugui).

        Unity maps such a legacy name to a package's assemblies. Accept it only when the
        name is a reachable locked package name without its com. prefix and the owner's
        own Bee metadata selects assemblies owned by that package. A name that matches
        no locked package stays unknown; no per-name table exists.
        """
        packages = [name for name in self.packages if name.lower() in (reference.lower(), "com." + reference.lower())]
        if len(packages) != 1:
            return None
        root = self.packages[packages[0]]
        names = sorted({assembly for path in owner_references
                        if (assembly := self.reference_assembly(path)) and self.assembly_roots[assembly] == root})
        if not names:
            raise ResolutionError(f"Legacy asmdef alias {reference} has no {packages[0]} assemblies in the owner's Bee metadata; "
                                  "rebuild it in Unity")
        return names

    def authorize_reference(self, path: Path) -> Path:
        path = path.resolve()
        if not path.is_file() or path.suffix.lower() != ".dll":
            raise ResolutionError(f"Reference DLL does not exist: {path}")
        script_assemblies = self.library / "ScriptAssemblies"
        if path.parent == script_assemblies.resolve() and inside(path, self.root):
            self.assembly_name(path.stem)  # Reject stale compiled assemblies from removed packages.
            return path
        if path in self.precompiled.get(path.name.lower(), []):
            return path
        raise ResolutionError(f"Reference denied: {path}; only this project's authorized package/Assets DLLs "
                              "and current asmdef ScriptAssemblies are accepted")

    def unique_plugin(self, name: str) -> Path:
        candidates = set(self.precompiled.get(name.lower(), []))
        if not candidates:
            raise ResolutionError(f"Unknown or removed-package precompiled reference {name}")
        if len(candidates) != 1:
            raise ResolutionError(f"Ambiguous precompiled DLL {name}; initialize this project's selected "
                                  "asmdef Bee response file in Unity to record PluginImporter selection")
        return candidates.pop()

    def bee_references(self, name: str) -> tuple[Path | None, set[Path]]:
        """Read reference entries only; never execute or reuse a Bee response file."""
        artifacts = self.library / "Bee/artifacts"
        if not inside(artifacts, self.root):
            raise ResolutionError("Bee artifacts point outside the selected project")
        candidates = sorted(artifacts.rglob(f"{name}.rsp"))
        if not candidates:
            return None, set()
        if len(candidates) != 1:
            raise ResolutionError(f"Ambiguous Bee response metadata for {name}; keep one current "
                                  "project-local artifact or use Unity to rebuild this project's Library")
        rsp = candidates[0]
        if not inside(rsp, artifacts):
            raise ResolutionError("Bee response metadata points outside the selected project")
        references: set[Path] = set()
        for number, raw in enumerate(rsp.read_text(encoding="utf-8-sig").splitlines(), 1):
            line = raw.strip()
            # Unity emits one argument per line. Accept only a single reference
            # path, without aliases, lists, nested response files or extra flags.
            if not re.match(r"^[-/](?:r|reference)\b", line, re.I):
                continue
            match = re.fullmatch(r'[-/](?:r|reference):(?:"([^"\r\n]+)"|([^\s"\r\n]+))', line, re.I)
            value = (match[1] or match[2]) if match else ""
            if not value or any(char in value for char in (";", ",", "=", "\x00")):
                raise ResolutionError(f"Malformed Bee reference at {rsp}:{number}")
            path = Path(value)
            path = path if path.is_absolute() else self.root / path
            # Reject traversals/symlinks before classifying by assembly basename.
            if inside(path, artifacts) and path.name.endswith(".ref.dll"):
                dependency = path.name[:-len(".ref.dll")]
                self.assembly_name(dependency)
                if not path.is_file():
                    path = self.library / "ScriptAssemblies" / f"{dependency}.dll"
                else:
                    references.add(path.resolve())
                    continue
            if self.editor and inside(path, self.editor) and any(inside(path, self.editor / relative) for relative in (
                    "Managed", "NetStandard", "UnityReferenceAssemblies", "BCLExtensions/TargetingPacks", "PlaybackEngines")):
                if not path.is_file() or path.suffix.lower() != ".dll":
                    raise ResolutionError(f"Missing Editor framework Bee reference: {path}")
                references.add(path.resolve())
            else:
                references.add(self.authorize_reference(path))
        if not references:
            raise ResolutionError(f"Bee response metadata has no references: {rsp}; rebuild it in Unity")
        return rsp.resolve(), references

    def reference_assembly(self, path: Path) -> str | None:
        if inside(path, self.library / "Bee/artifacts") and path.name.endswith(".ref.dll"):
            return self.assembly_name(path.name[:-len(".ref.dll")])
        if path.parent == (self.library / "ScriptAssemblies").resolve() and inside(path, self.root):
            return self.assembly_name(path.stem)
        return None

    def reference_identity(self, path: Path) -> str:
        # Bee reference assemblies and ScriptAssemblies outputs share identity.
        return (self.reference_assembly(path) or path.stem).lower()

    def resolve(self, name: str, include_tests: bool, extra: list[str]) -> dict:
        name = self.assembly_name(name)
        asmdef, data = self.assemblies[name]
        if test_assembly(data, asmdef, self.assembly_roots[name]) and not include_tests:
            raise ResolutionError(f"{name} is a test assembly; pass --include-tests to select it")
        # asmref folders attach sources from elsewhere; fail rather than claim a partial compile.
        roots = [self.root / "Assets", *self.packages.values()]
        for root in roots:
            for asmref in root.rglob("*.asmref"):
                if any(p.endswith("~") for p in asmref.relative_to(root).parts):
                    continue
                reference = read_json(asmref).get("reference", "")
                if reference == name or (reference.startswith("GUID:") and self.guids.get(reference[5:].lower()) == name):
                    raise ResolutionError(f"{name} has attached asmref sources ({asmref}); use Unity for this assembly")
        sources = []
        for path in sorted(asmdef.parent.rglob("*.cs")):
            relative = path.relative_to(asmdef.parent)
            if any(p.endswith("~") or p.startswith(".") for p in relative.parts):
                continue
            if not inside(path, asmdef.parent):
                raise ResolutionError(f"Source escapes assembly root: {path}")
            parent = path.parent
            while parent != asmdef.parent:
                if any(parent.glob("*.asmdef")) or any(parent.glob("*.asmref")):
                    break
                parent = parent.parent
            else:
                sources.append(str(path.resolve()))
        if not sources:
            raise ResolutionError(f"No C# sources selected for {name}")
        metadata, references = self.bee_references(name)
        selected = {self.reference_identity(path) for path in references}
        selected_assemblies = {self.reference_assembly(path) for path in references}
        if name.lower() in selected:
            raise ResolutionError(f"Bee metadata references its own selected assembly {name}")
        def dependency_names(reference: str, owner: dict, owner_name: str, direct_reference: bool = False) -> list[str]:
            engine = self.engine_reference(reference)
            if engine is None:
                if reference not in self.assemblies and not (reference.startswith("GUID:") and reference[5:].lower() in self.guids):
                    plugins = (self.plugin_guids.get(reference[5:].lower(), []) if reference.startswith("GUID:")
                               else self.package_plugins.get(reference.lower(), []))
                    if plugins:
                        selected_plugins = set(plugins) & references if metadata and direct_reference else set(plugins)
                        if len(selected_plugins) != 1:
                            raise ResolutionError(f"Missing or ambiguous selected package plugin {reference}")
                        if not metadata or direct_reference:
                            references.update(selected_plugins)
                        return []
                    owner_metadata = metadata if owner_name == name else self.bee_references(owner_name)[0]
                    if not reference.startswith("GUID:") and owner_metadata:
                        owner_references = bee_selected if owner_name == name else self.bee_references(owner_name)[1]
                        aliases = self.package_alias(reference, owner_references)
                        if aliases:
                            return aliases
                    if owner_name != name and owner_metadata:
                        # Unity itself compiled this dependency without the absent assembly (a package
                        # outside the lock). Nothing is referenced or authorized; only the root's own
                        # asmdef references must all resolve.
                        print(f"unity-csc: note: {owner_name} references {reference}, which no asmdef in this "
                              "project carries; its own Bee metadata compiled without it", file=sys.stderr)
                        return []
                return [self.assembly_name(reference)]
            if owner.get("noEngineReferences"):
                raise ResolutionError(f"Engine alias {reference} conflicts with noEngineReferences")
            if metadata and engine not in references:
                raise ResolutionError(f"Bee metadata lacks selected Editor engine module for {reference}; rebuild it in Unity")
            references.add(engine)
            return []

        bee_selected = set(references)
        direct = {dependency for ref in data.get("references", [])
                  for dependency in dependency_names(ref, data, name, True)}
        pending = list(direct)
        seen = {name}
        while pending:
            dependency = self.assembly_name(pending.pop())
            if dependency in seen:
                continue
            seen.add(dependency)
            dep_path, dep_data = self.assemblies[dependency]
            if test_assembly(dep_data, dep_path, self.assembly_roots[dependency]) and not include_tests:
                raise ResolutionError(f"Dependency {dependency} is a test assembly; pass --include-tests")
            if metadata:
                if dependency not in selected_assemblies and dependency in direct:
                    raise ResolutionError(f"Bee metadata lacks current asmdef dependency {dependency}; rebuild it in Unity")
            else:
                references.add(self.authorize_reference(self.library / "ScriptAssemblies" / f"{dependency}.dll"))
            pending.extend(resolved for ref in dep_data.get("references", [])
                           for resolved in dependency_names(ref, dep_data, dependency))
        if data.get("overrideReferences"):
            for plugin in data.get("precompiledReferences", []):
                if metadata:
                    if not references.intersection(self.precompiled.get(plugin.lower(), [])):
                        raise ResolutionError(f"Bee metadata lacks current precompiled reference {plugin}; rebuild it in Unity")
                else:
                    references.add(self.unique_plugin(plugin))
        elif not metadata:
            references.update(self.unique_plugin(key) for key in self.precompiled)
        references.update(self.authorize_reference(Path(path)) for path in extra)
        identities: dict[str, Path] = {}
        for path in references:
            identity = self.reference_identity(path)
            if identity in identities and identities[identity] != path:
                raise ResolutionError(f"Ambiguous selected reference {identity}: {identities[identity]} and {path}")
            identities[identity] = path
            assembly = self.reference_assembly(path)
            if assembly:
                dep_path, dep_data = self.assemblies[assembly]
                if test_assembly(dep_data, dep_path, self.assembly_roots[assembly]) and not include_tests:
                    raise ResolutionError(f"Dependency {assembly} is a test assembly; pass --include-tests")
        return {"project": str(self.root), "assembly": name, "asmdef": str(asmdef),
                "reference_metadata": str(metadata) if metadata else None,
                "packages": {key: str(value) for key, value in sorted(self.packages.items())},
                "sources": sources, "references": sorted(str(path) for path in references),
                "include_tests": include_tests, "allow_unsafe": bool(data.get("allowUnsafeCode")),
                "limitations": ["Not a Unity build: no source generators, analyzers, import pipeline or test execution",
                                ("PluginImporter selection comes from validated project-local Bee reference entries; other Bee arguments are ignored"
                                 if metadata else "Plugin importer settings (platform/native/isExplicitlyReferenced) are not evaluated without Bee metadata; DLLs are auto-referenced unless overrideReferences selects them, and ambiguous selected names are denied"),
                                "ProjectSettings scriptingDefineSymbols are not read (supply them with EXTRA_DEFINES or --define); the selected asmdef versionDefines are derived from locked package versions, those of dependencies are not",
                                "Only the selected asmdef is compiled; dependencies must already be compiled in this project's Library"]}


def editor_data(explicit: str | None, project: Path) -> Path | None:
    if explicit:
        path = Path(explicit).resolve()
        if path.is_file():
            path = path.parent
        for candidate in (path, path / "Data", path / "Contents"):
            if (candidate / "Managed").is_dir() and (candidate / "NetStandard").is_dir():
                return candidate
        raise ResolutionError(f"--unity-editor needs an Editor/Data directory or editor executable: {explicit}")
    version_file = project / "ProjectSettings/ProjectVersion.txt"
    if not version_file.is_file():
        return None
    match = re.search(r"^m_EditorVersion:\s*(\S+)", version_file.read_text(encoding="utf-8-sig"), re.M)
    if not match:
        return None
    version = match[1]
    hubs = [Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Unity/Hub/Editor",
            Path("/Applications/Unity/Hub/Editor"), Path.home() / "Unity/Hub/Editor",
            Path("/opt/unity/Hub/Editor")]
    for hub in hubs:
        for relative in ("Editor/Data", "Unity.app/Contents"):
            candidate = hub / version / relative
            if (candidate / "Managed").is_dir():
                return candidate.resolve()
    return None


def framework_references(editor: Path, no_engine: bool) -> list[Path]:
    standard = editor / "NetStandard/ref/2.1.0/netstandard.dll"
    if not standard.is_file():
        raise ResolutionError(f"Missing Unity .NET Standard 2.1 reference assembly: {standard}")
    refs = [standard, *sorted((editor / "NetStandard/compat/2.1.0/shims/netfx").glob("*.dll"))]
    if not no_engine:
        refs.extend(sorted((editor / "Managed/UnityEngine").glob("*.dll")))
        refs.extend(sorted((editor / "Managed").glob("UnityEditor*.dll")))
        refs.extend(sorted((editor / "Managed/UnityEditor").glob("*.dll")))
    return refs


def compiler_command(explicit: str | None, editor: Path, dotnet: str) -> list[str]:
    if explicit:
        compiler = Path(explicit).resolve()
    else:
        candidates = sorted((editor / "DotNetSdk/sdk").glob("*/Roslyn/bincore/csc.dll"))
        candidates += [editor / "Tools/Roslyn/csc.dll", editor / "Tools/Roslyn/csc.exe"]
        compiler = next((path for path in candidates if path.is_file()), None)
        if compiler is None:
            raise ResolutionError("Unity C# compiler not found; pass --csc /path/to/csc.dll and --dotnet if needed")
    if not compiler.is_file():
        raise ResolutionError(f"C# compiler does not exist: {compiler}")
    if compiler.suffix.lower() == ".dll":
        host = shutil.which(dotnet)
        if not host:
            raise ResolutionError("dotnet host not found; install it or supply --dotnet PATH")
        return [host, str(compiler)]
    return [str(compiler)]


def quote_rsp(value: str) -> str:
    if any(char in value for char in ('"', '\n', '\r')):
        raise ResolutionError("Quotes/newlines are not supported in compiler paths")
    return '"' + value + '"'


def version_defines(project: Path) -> set[str]:
    """Derive the commonly used Editor version symbols from this project only."""
    path = project / "ProjectSettings/ProjectVersion.txt"
    if not path.is_file():
        return set()
    match = re.search(r"^m_EditorVersion:\s*(\d+)\.(\d+)\.(\d+)",
                      path.read_text(encoding="utf-8-sig"), re.M)
    if not match:
        return set()
    major, minor, patch = map(int, match.groups())
    symbols = {f"UNITY_{major}", f"UNITY_{major}_{minor}", f"UNITY_{major}_{minor}_{patch}"}
    # Unity 6 moved from year numbering to 6000; preserve historical OR_NEWER symbols.
    for year in range(2017, min(major, 2023) + 1):
        for release in range(1, 5):
            if (year, release) <= (major, minor):
                symbols.add(f"UNITY_{year}_{release}_OR_NEWER")
    if major >= 6000:
        for release in range(minor + 1):
            symbols.add(f"UNITY_6000_{release}_OR_NEWER")
    return symbols


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True, type=Path, help="Exact Unity project, including its own Library")
    parser.add_argument("--assembly", required=True, help="asmdef name (including digit-leading names), or GUID:...")
    parser.add_argument("--output-name", help="Output assembly identity, for InternalsVisibleTo; defaults to asmdef name")
    parser.add_argument("--define", action="append", default=[], help="Additional symbols; repeat or separate with semicolons")
    parser.add_argument("--include-tests", action="store_true", help="Allow selection/references of test asmdefs (does not run tests)")
    parser.add_argument("--resolve-only", action="store_true", help="Print source/reference plan as JSON; do not invoke csc or write files")
    parser.add_argument("--reference", action="append", default=[], help="Extra DLL, subject to the same package ownership checks")
    parser.add_argument("--unity-editor", help="Editor executable, Editor directory or Editor/Data; otherwise detect exact ProjectVersion")
    parser.add_argument("--csc", help="Explicit csc.dll/csc.exe (no automatic SDK substitution)")
    parser.add_argument("--dotnet", default="dotnet", help="Host for csc.dll")
    parser.add_argument("--output-dir", type=Path, help="Artifact directory below Factory scratch/state; default is a unique scratch directory")
    args = parser.parse_args(argv)
    try:
        print("unity-csc: Embedded third-party test assemblies are excluded unless requested with --include-tests; "
              "only the selected asmdef is compiled. This fallback does not run tests.", file=sys.stderr)
        editor = editor_data(args.unity_editor, args.project.resolve())
        project = Project(args.project, editor)
        plan = project.resolve(args.assembly, args.include_tests, args.reference)
        output_name = args.output_name or plan["assembly"]
        if not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*", output_name) or output_name.lower().endswith(".dll"):
            raise ResolutionError("Output name must be an assembly name without a path or .dll extension")
        symbols = {"UNITY_EDITOR", "UNITY_STANDALONE", "UNITY_STANDALONE_WIN" if os.name == "nt" else
                   ("UNITY_STANDALONE_OSX" if sys.platform == "darwin" else "UNITY_STANDALONE_LINUX")}
        symbols.update(version_defines(project.root))
        asmdef_data = project.assemblies[plan["assembly"]][1]
        symbols.update(project.version_defines(asmdef_data))
        if args.include_tests:
            symbols.add("UNITY_INCLUDE_TESTS")
        for value in [os.environ.get("EXTRA_DEFINES", ""), *args.define]:
            symbols.update(filter(None, re.split(r"[;,\s]+", value)))
        if any(not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", symbol) for symbol in symbols):
            raise ResolutionError("Defines must be C# identifiers")
        plan.update(output_name=output_name, defines=sorted(symbols), unity_editor=str(editor) if editor else None)
        # Constraints are ANDed, with || alternatives. versionDefines symbols come from
        # the selected asmdef and the locked package versions above.
        for constraint in asmdef_data.get("defineConstraints", []):
            alternatives = [part.strip() for part in constraint.split("||")]
            if not any((part[1:] not in symbols) if part.startswith("!") else part in symbols for part in alternatives):
                raise ResolutionError(f"Unsatisfied asmdef defineConstraint {constraint}; supply --define or use Unity")
        platforms = asmdef_data.get("includePlatforms", [])
        if (platforms and "Editor" not in platforms) or "Editor" in asmdef_data.get("excludePlatforms", []):
            raise ResolutionError("Selected asmdef does not target Editor; this harness only performs Editor compilation")
        if args.resolve_only:
            print(json.dumps(plan, indent=2))
            return 0
        if editor is None:
            raise ResolutionError("Matching Unity Editor not found; pass --unity-editor /path/to/Editor/Data")
        for limitation in plan["limitations"]:
            print(f"unity-csc limitation: {limitation}", file=sys.stderr)
        command = compiler_command(args.csc, editor, args.dotnet)
        framework = ([] if plan["reference_metadata"] else
                     framework_references(editor, asmdef_data.get("noEngineReferences", False)))
        scratch = Path(fstate.scratch()).resolve()
        state = Path(fstate.persistent()).resolve()
        output = args.output_dir.resolve() if args.output_dir else scratch / "unity-csc" / fstate.unique_suffix()
        if not (inside(output, scratch) or inside(output, state)):
            raise ResolutionError("--output-dir must be below Factory scratch/state (scripts/lib/fstate.py)")
        if inside(output, project.root):
            raise ResolutionError("--output-dir must be outside the project; checks never write into product repos")
        output.mkdir(parents=True, exist_ok=True)
        destination = output / f"{output_name}.dll"
        rsp = output / f"{output_name}.rsp"
        arguments = ["-nologo", "-target:library", "-nostdlib+", "-langversion:9.0",
                     "-define:" + ";".join(plan["defines"]), "-out:" + quote_rsp(str(destination))]
        if plan["allow_unsafe"]:
            arguments.append("-unsafe+")
        references = sorted(set(plan["references"]) | {str(path) for path in framework})
        arguments.extend("-reference:" + quote_rsp(path) for path in references)
        arguments.extend(quote_rsp(path) for path in plan["sources"])
        # An old output must not turn a no-op compiler into success evidence.
        if destination.exists() or rsp.exists():
            raise ResolutionError(f"Output already exists in {output}; choose a fresh --output-dir")
        rsp.write_text("\n".join(arguments) + "\n", encoding="utf-8")
        print(f"unity-csc: {len(plan['sources'])} sources, {len(references)} references; output {destination}", file=sys.stderr)
        print("unity-csc: " + shlex.join([*command, "@" + str(rsp)]), file=sys.stderr)
        completed = subprocess.run([*command, "@" + str(rsp)], check=False)
        if completed.returncode:
            return completed.returncode if completed.returncode > 0 else 1
        if not destination.is_file() or destination.stat().st_size == 0:
            raise ResolutionError(f"Compiler exited zero but did not produce a nonempty assembly: {destination}")
        print(f"OK: unity-csc assembly={output_name} sources={len(plan['sources'])} "
              f"references={len(references)} errors=0 output={destination}")
        return 0
    except (ResolutionError, OSError, ValueError, TypeError) as exc:
        print(f"unity-csc: ERROR: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
