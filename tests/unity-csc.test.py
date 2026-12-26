"""CLI regression fixtures for scripts/checks/unity-csc.py (no compiler required)."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
HARNESS = ROOT / "scripts/checks/unity-csc.py"


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value) if isinstance(value, dict) else value, encoding="utf-8")
    return path


class ResolutionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="unity-csc-")
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name).resolve()
        self.project = self.base / "project with spaces"
        self.manifest = {}
        self.lock = {}
        (self.project / "Library/ScriptAssemblies").mkdir(parents=True)
        self.asmdef(self.project / "Assets/App", "App")
        self.env = dict(os.environ, EXTRA_DEFINES="", TMPDIR=str(self.base),
                        RPG_FACTORY_STATE_DIR=str(self.base / "state"),
                        RPG_FACTORY_WORKSPACE=str(self.base / "workspace"))
        self.metadata()

    def metadata(self):
        write(self.project / "Packages/manifest.json", {"dependencies": self.manifest})
        write(self.project / "Packages/packages-lock.json", {"dependencies": self.lock})

    def asmdef(self, directory, name, **options):
        path = write(directory / f"{name}.asmdef", dict(name=name, references=[], **options))
        write(directory / "Source.cs", "class Source {}\n")
        return path

    def app(self, **options):
        write(self.project / "Assets/App/App.asmdef", dict(name="App", **options))

    def package(self, name="com.gdk.3rd", version="1.0.0", direct=True, suffix=None, **entry):
        if direct:
            self.manifest[name] = version
        self.lock[name] = dict(version=version, source="registry", dependencies={}) | entry
        directory = self.project / "Library/PackageCache" / f"{name}@{suffix or version}"
        write(directory / "package.json", {"name": name, "version": version})
        self.metadata()
        return directory

    def dll(self, name):
        return write(self.project / "Library/ScriptAssemblies" / f"{name}.dll", "stale-or-current")

    def bee(self, *references, assembly="App", dag="current.dag", arguments=()):
        lines = [*arguments, *[f'-r:"{path}"' for path in references]]
        return write(self.project / "Library/Bee/artifacts" / dag / f"{assembly}.rsp", "\n".join(lines))

    def git_package(self):
        name = "com.gdk.3rd"
        url = "https://example.invalid/pkg.git#main"
        fingerprint = "23099ada08c0396d883aa3d1c81d7361aaba0b7c"
        directory = self.package(name, version=url, source="git", suffix=fingerprint[:12],
                                 hash="9dbe0f559943dfaac5e6b452072fe1e7195e0a39")
        write(directory / "package.json", {"name": name, "version": "1.2.3"})
        self.resolution_path = self.project / "Library/PackageManager/projectResolution.json"
        self.resolution_key = f"{name}@{url}"
        self.resolution_record = {"name": name, "source": "git", "resolvedPath": str(directory),
                                  "fingerprint": fingerprint, "version": "1.2.3"}
        self.resolution = {"context": {"projectPath": str(self.project / "Packages")},
                           "outputs": {self.resolution_key: self.resolution_record}}
        write(self.resolution_path, self.resolution)
        return directory

    def run_cli(self, *args, success=True):
        result = subprocess.run([sys.executable, "-B", str(HARNESS), "--project", str(self.project),
                                 "--assembly", "App", "--resolve-only", *map(str, args)],
                                env=self.env, cwd=self.base, text=True, capture_output=True, timeout=20)
        self.assertEqual(result.returncode, 0 if success else 1, result.stdout + result.stderr)
        if success:
            return json.loads(result.stdout), result.stderr
        self.assertIn("ERROR:", result.stderr)
        return result.stderr

    def removed(self):
        directory = self.package()
        self.asmdef(directory / "Runtime", "3rd.IAP")
        self.dll("3rd.IAP")
        plugin = write(directory / "Plugins/Removed.Native.dll", "stale")
        self.manifest.clear()  # Keep stale lock, cache, asmdef and compiled DLLs.
        self.metadata()
        return plugin

    def test_removed_package_asmdef_reference_is_denied(self):
        self.removed()
        self.app(references=["3rd.IAP"])
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_removed_package_explicit_script_assembly_is_denied(self):
        self.removed()
        self.assertIn("removed-package", self.run_cli("--reference", self.dll("3rd.IAP"), success=False))

    def test_removed_package_explicit_precompiled_dll_is_denied(self):
        plugin = self.removed()
        self.assertIn("Reference denied", self.run_cli("--reference", plugin, success=False))

    def test_removed_package_precompiled_name_is_denied(self):
        self.removed()
        self.app(overrideReferences=True, precompiledReferences=["Removed.Native.dll"])
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_stale_lock_and_cache_do_not_auto_reference_removed_plugins(self):
        self.removed()
        plan, _ = self.run_cli()
        self.assertEqual(plan["packages"], {})
        self.assertEqual(plan["references"], [])

    def test_authorized_transitive_graph_and_digit_leading_name(self):
        parent = self.package("com.parent", dependencies={"com.child": "2.0.0"})
        child = self.package("com.child", "2.0.0", direct=False)
        self.asmdef(parent / "Runtime", "Parent")
        # Include an assembly dependency as well as a package dependency.
        write(parent / "Runtime/Parent.asmdef", {"name": "Parent", "references": ["3rd.Child"]})
        self.asmdef(child / "Runtime", "3rd.Child")
        self.app(references=["Parent"])
        expected = {str(self.dll(name)) for name in ("Parent", "3rd.Child")}
        plan, _ = self.run_cli()
        self.assertEqual(set(plan["packages"]), {"com.parent", "com.child"})
        self.assertEqual(set(plan["references"]), expected)
        selected, _ = self.run_cli("--assembly", "3rd.Child")
        self.assertEqual(selected["assembly"], "3rd.Child")

    def test_registry_cache_uses_exact_metadata_version(self):
        exact = self.package(suffix="abcdef012345")
        self.asmdef(exact / "Runtime", "3rd.Current")
        stale = exact.parent / "com.gdk.3rd@0.9.0"
        write(stale / "package.json", {"name": "com.gdk.3rd", "version": "0.9.0"})
        write(stale / "Stale.dll", "stale")
        plan, _ = self.run_cli()
        self.assertEqual(Path(plan["packages"]["com.gdk.3rd"]), exact)
        self.assertEqual(plan["references"], [])

    def test_wrong_cache_version_cannot_satisfy_lock(self):
        directory = self.package()
        write(directory / "package.json", {"name": "com.gdk.3rd", "version": "9.0.0"})
        self.assertIn("0 exact cache matches", self.run_cli(success=False))

    def test_ambiguous_exact_cache_is_denied(self):
        directory = self.package()
        shutil.copytree(directory, directory.parent / "com.gdk.3rd@duplicate")
        self.assertIn("2 exact cache matches", self.run_cli(success=False))

    def test_git_cache_content_fingerprint_uses_locked_url_mapping(self):
        directory = self.git_package()
        # Other revisions of the same package must not override the URL mapping.
        stale = directory.with_name("com.gdk.3rd@012345abcdef")
        shutil.copytree(directory, stale)
        write(stale / "Stale.dll", "stale")
        self.asmdef(directory / "Runtime", "3rd.Current")
        self.app(references=["3rd.Current"])
        compiled = self.dll("3rd.Current")
        plan, _ = self.run_cli()
        self.assertEqual(Path(plan["packages"]["com.gdk.3rd"]), directory)
        self.assertEqual(plan["references"], [str(compiled)])

    def test_git_cache_without_mapping_requires_legacy_commit_prefix(self):
        self.git_package()
        self.resolution_path.unlink()
        # A single plausible cache is still insufficient evidence for a locked URL.
        self.assertIn("0 exact cache matches", self.run_cli(success=False))

    def test_legacy_git_cache_requires_locked_commit_prefix(self):
        directory = self.package(version="https://example.invalid/pkg.git#main", source="git",
                                 suffix="abcdef012345", hash="abcdef0123456789012345678901234567890123")
        write(directory / "package.json", {"name": "com.gdk.3rd", "version": "1.2.3"})
        plan, _ = self.run_cli()
        self.assertEqual(Path(plan["packages"]["com.gdk.3rd"]), directory)
        directory.rename(directory.with_name("com.gdk.3rd@012345abcdef"))
        self.assertIn("0 exact cache matches", self.run_cli(success=False))

    def test_git_resolution_mismatches_are_denied(self):
        directory = self.git_package()
        original = json.dumps(self.resolution)
        cases = [
            ("foreign project", "context", "projectPath", str(self.base / "main/Packages"), "context projectPath"),
            ("nested project", "context", "projectPath", str(self.project / "Assets"), "context projectPath"),
            ("relative project", "context", "projectPath", "Packages", "context projectPath"),
            ("wrong name", "record", "name", "com.stale", "name/source mismatch"),
            ("wrong source", "record", "source", "registry", "name/source mismatch"),
            ("wrong fingerprint", "record", "fingerprint", "a" * 40, "fingerprint mismatch"),
            ("missing fingerprint", "record", "fingerprint", None, "fingerprint mismatch"),
            ("wrong version", "record", "version", "9.0.0", "identity/version mismatch"),
            ("URL as version", "record", "version", self.lock["com.gdk.3rd"]["version"], "identity/version mismatch"),
            ("relative cache", "record", "resolvedPath", directory.name, "absolute resolvedPath"),
            ("foreign cache", "record", "resolvedPath", str(self.base / "main/Library/PackageCache" / directory.name),
             "not this project's PackageCache"),
        ]
        for label, target, key, value, error in cases:
            with self.subTest(label=label):
                resolution = json.loads(original)
                selected = resolution["context"] if target == "context" else resolution["outputs"][self.resolution_key]
                selected[key] = value
                write(self.resolution_path, resolution)
                self.assertIn(error, self.run_cli(success=False))

    def test_git_resolution_stale_url_does_not_fall_back_to_legacy_cache(self):
        directory = self.git_package()
        legacy = directory.with_name("com.gdk.3rd@" + self.lock["com.gdk.3rd"]["hash"][:12])
        shutil.copytree(directory, legacy)
        self.resolution["outputs"] = {self.resolution_key + "-stale": self.resolution_record}
        write(self.resolution_path, self.resolution)
        self.assertIn("no mapping for locked package", self.run_cli(success=False))

    def test_git_resolution_duplicate_package_mappings_are_denied(self):
        self.git_package()
        self.resolution["outputs"][self.resolution_key + "-stale"] = dict(self.resolution_record)
        write(self.resolution_path, self.resolution)
        self.assertIn("Ambiguous git resolution", self.run_cli(success=False))

    def test_git_resolution_package_identity_mismatches_are_denied(self):
        directory = self.git_package()
        for metadata in ({"name": "com.stale", "version": "1.2.3"},
                         {"name": "com.gdk.3rd", "version": "9.0.0"}):
            with self.subTest(metadata=metadata):
                write(directory / "package.json", metadata)
                self.assertIn("identity/version mismatch", self.run_cli(success=False))

    def test_git_resolution_missing_mapped_cache_never_uses_another_candidate(self):
        directory = self.git_package()
        shutil.copytree(directory, directory.with_name("com.gdk.3rd@012345abcdef"))
        shutil.rmtree(directory)
        self.assertIn("not this project's PackageCache", self.run_cli(success=False))

    def test_removed_git_package_mapping_does_not_authorize_assembly(self):
        directory = self.git_package()
        self.asmdef(directory / "Runtime", "3rd.Removed")
        compiled = self.dll("3rd.Removed")
        plugin = write(directory / "Plugins/Removed.dll", "stale")
        self.manifest.clear()  # Leave lock, URL mapping, cache and compiled DLLs behind.
        self.metadata()
        plan, _ = self.run_cli()
        self.assertEqual(plan["packages"], {})
        self.assertEqual(plan["references"], [])
        self.assertIn("removed-package", self.run_cli("--reference", compiled, success=False))
        self.assertIn("Reference denied", self.run_cli("--reference", plugin, success=False))
        self.app(references=["3rd.Removed"])
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_manifest_lock_mismatch_is_denied(self):
        self.package()
        self.manifest["com.gdk.3rd"] = "2.0.0"
        self.metadata()
        self.assertIn("Manifest/lock mismatch", self.run_cli(success=False))

    def test_linked_worktree_missing_library_never_uses_main(self):
        main = self.base / "main"
        shutil.copytree(self.project, main)
        write(self.project / ".git", "gitdir: ../main/.git/worktrees/linked\n")
        shutil.rmtree(self.project / "Library")
        self.env["RPG_FACTORY_WORKSPACE"] = str(main.parent)
        error = self.run_cli(success=False)
        self.assertIn("project-local Library", error)
        self.assertIn("never used", error)

    def test_other_checkout_explicit_reference_is_denied(self):
        foreign = write(self.base / "main/Library/ScriptAssemblies/App.dll", "foreign")
        self.assertIn("Reference denied", self.run_cli("--reference", foreign, success=False))

    def test_authorized_explicit_references_are_accepted(self):
        directory = self.package()
        self.asmdef(directory / "Runtime", "3rd.IAP")
        compiled = self.dll("3rd.IAP")
        plugin = write(directory / "Plugins/Allowed.dll", "current")
        plan, _ = self.run_cli("--reference", compiled, "--reference", plugin)
        self.assertEqual(set(plan["references"]), {str(compiled), str(plugin)})

    def test_linked_worktree_cache_never_falls_back_to_main(self):
        directory = self.package()
        main = self.base / "main"
        shutil.copytree(self.project, main)
        write(self.project / ".git", "gitdir: ../main/.git/worktrees/linked\n")
        shutil.rmtree(directory)
        self.env["RPG_FACTORY_WORKSPACE"] = str(main.parent)
        self.assertIn("0 exact cache matches", self.run_cli(success=False))

    def test_defines_and_output_identity(self):
        self.env["EXTRA_DEFINES"] = "FEATURE_A;FEATURE_B,FEATURE_C FEATURE_D"
        plan, _ = self.run_cli("--define", "EXPLICIT;ANOTHER", "--output-name", "Friend.Tests")
        self.assertEqual(plan["output_name"], "Friend.Tests")
        self.assertTrue({"FEATURE_A", "FEATURE_B", "FEATURE_C", "FEATURE_D", "EXPLICIT", "ANOTHER"}
                        <= set(plan["defines"]))
        self.assertIn("UNITY_EDITOR", plan["defines"])
        self.assertTrue(any("scriptingDefineSymbols" in item for item in plan["limitations"]))
        self.assertTrue(any("isExplicitlyReferenced" in item for item in plan["limitations"]))

    def test_bee_importer_selection_disambiguates_managed_variants_and_excludes_native(self):
        directory = self.package()
        r3 = [write(directory / f"lib/{target}/R3.dll", "managed")
              for target in ("netstandard2.0", "netstandard2.1")]
        newtonsoft = [write(directory / f"lib/{target}/Newtonsoft.Json.dll", "managed")
                      for target in ("net45", "netstandard2.0", "net6.0")]
        for platform in ("x86", "x64", "arm64"):
            write(directory / f"native/{platform}/libonigwrap.dll", "native")
            write(directory / f"native/{platform}/sqlite3.dll", "native")
        editor = self.base / "Editor/Data"
        (editor / "Managed").mkdir(parents=True)
        (editor / "NetStandard").mkdir()
        bcl = write(editor / "BCLExtensions/TargetingPacks/netstandard2.1/ref/Bcl.dll", "framework")
        # Duplicate BCL/plugin identities also require the importer selection.
        write(self.project / "Assets/Plugins/Bcl.dll", "unselected")
        selected = [r3[1], newtonsoft[1], bcl]
        metadata = self.bee(*selected)
        plan, _ = self.run_cli("--unity-editor", editor)
        self.assertEqual(set(plan["references"]), set(map(str, selected)))
        self.assertEqual(plan["reference_metadata"], str(metadata))
        self.assertTrue(any("PluginImporter selection comes from" in item for item in plan["limitations"]))
        self.assertFalse(any("DLLs are auto-referenced" in item for item in plan["limitations"]))

    def test_no_bee_duplicate_auto_references_fail_with_actionable_message(self):
        directory = self.package()
        for target in ("netstandard2.0", "netstandard2.1"):
            write(directory / f"lib/{target}/R3.dll", "managed")
        self.assertIn("PluginImporter selection", self.run_cli(success=False))
        self.app(overrideReferences=True, precompiledReferences=["R3.dll"])
        self.assertIn("Ambiguous precompiled DLL R3.dll", self.run_cli(success=False))

    def test_unselected_duplicates_do_not_fail_without_bee(self):
        directory = self.package()
        for platform in ("x86", "x64"):
            write(directory / f"native/{platform}/sqlite3.dll", "native")
        selected = write(directory / "Managed.dll", "managed")
        self.app(overrideReferences=True, precompiledReferences=["Managed.dll"])
        plan, _ = self.run_cli()
        self.assertEqual(plan["references"], [str(selected)])
        self.assertIsNone(plan["reference_metadata"])

    def test_bee_removed_package_references_are_denied_even_with_stale_lock_and_artifacts(self):
        plugin = self.removed()
        stale_ref = write(self.project / "Library/Bee/artifacts/current.dag/3rd.IAP.ref.dll", "stale")
        for reference, error in ((plugin, "Reference denied"), (self.dll("3rd.IAP"), "removed-package"),
                                 (stale_ref, "removed-package")):
            with self.subTest(reference=reference):
                self.bee(reference)
                self.assertIn(error, self.run_cli(success=False))

    def test_bee_ref_assembly_requires_current_asmdef_and_can_map_to_own_script_assembly(self):
        directory = self.package()
        self.asmdef(directory / "Runtime", "3rd.Current")
        self.app(references=["3rd.Current"])
        artifact = self.project / "Library/Bee/artifacts/current.dag/3rd.Current.ref.dll"
        self.bee(artifact.relative_to(self.project))
        write(artifact, "reference assembly")
        plan, _ = self.run_cli()
        self.assertEqual(plan["references"], [str(artifact)])
        artifact.unlink()
        compiled = self.dll("3rd.Current")
        plan, _ = self.run_cli()
        self.assertEqual(plan["references"], [str(compiled)])
        compiled.unlink()
        self.assertIn("does not exist", self.run_cli(success=False))

    def test_bee_cross_checkout_references_never_use_basename_identity(self):
        directory = self.package()
        self.asmdef(directory / "Runtime", "3rd.Current")
        self.dll("3rd.Current")
        write(directory / "Plugins/Current.dll", "authorized")
        for relative in ("Library/PackageCache/com.gdk.3rd@1.0.0/Plugins/Current.dll",
                         "Library/ScriptAssemblies/3rd.Current.dll",
                         "Library/Bee/artifacts/current.dag/3rd.Current.ref.dll"):
            with self.subTest(relative=relative):
                foreign = write(self.base / "other checkout" / relative, "foreign")
                self.bee(foreign)
                self.assertIn("Reference denied", self.run_cli(success=False))

    def test_bee_other_editor_framework_is_denied(self):
        editor = self.base / "Editor/Data"
        (editor / "Managed").mkdir(parents=True)
        (editor / "NetStandard").mkdir()
        foreign = write(self.base / "OtherEditor/Data/Managed/UnityEngine.dll", "foreign")
        self.bee(foreign)
        self.assertIn("Reference denied", self.run_cli("--unity-editor", editor, success=False))

    def test_bee_missing_editor_framework_is_denied(self):
        editor = self.base / "Editor/Data"
        (editor / "Managed").mkdir(parents=True)
        (editor / "NetStandard").mkdir()
        self.bee(editor / "BCLExtensions/TargetingPacks/netstandard2.1/ref/Missing.dll")
        self.assertIn("Missing Editor framework", self.run_cli("--unity-editor", editor, success=False))

    def test_bee_duplicate_selected_identity_is_denied(self):
        directory = self.package()
        variants = [write(directory / f"lib/{target}/R3.dll", "managed")
                    for target in ("netstandard2.0", "netstandard2.1")]
        self.bee(*variants)
        self.assertIn("Ambiguous selected reference", self.run_cli(success=False))
        self.bee(variants[0])
        self.assertIn("Ambiguous selected reference", self.run_cli("--reference", variants[1], success=False))

    def test_bee_ambiguous_response_files_are_denied(self):
        plugin = write(self.project / "Assets/Plugin.dll", "managed")
        self.bee(plugin)
        self.bee(plugin, dag="stale.dag")
        self.assertIn("Ambiguous Bee response metadata", self.run_cli(success=False))

    def test_bee_malformed_reference_entries_are_denied(self):
        plugin = write(self.project / "Assets/Plugin.dll", "managed")
        for line in ('-r:"unfinished', '-r:', '-reference alias=Plugin.dll',
                     '-r:"Assets/Plugin.dll" -out:foreign.dll', '-r:alias=Assets/Plugin.dll',
                     '-r:Assets/Plugin.dll,Assets/Other.dll', '-r=Assets/Plugin.dll'):
            with self.subTest(line=line):
                self.bee(plugin, arguments=[line])
                self.assertIn("Malformed Bee reference", self.run_cli(success=False))

    def test_bee_empty_metadata_does_not_fall_back_to_plugin_glob(self):
        write(self.project / "Assets/Plugin.dll", "managed")
        self.bee(arguments=["-target:library"])
        self.assertIn("has no references", self.run_cli(success=False))

    def test_bee_long_reference_option_and_digit_leading_assembly_selection(self):
        directory = self.package()
        self.asmdef(directory / "Runtime", "3rd.Current")
        plugin = write(directory / "Plugins/Managed.dll", "managed")
        self.bee(assembly="3rd.Current", arguments=[f'-reference:"{plugin}"'])
        plan, _ = self.run_cli("--assembly", "3rd.Current")
        self.assertEqual(plan["references"], [str(plugin)])
        self.assertEqual(plan["assembly"], "3rd.Current")

    def test_bee_missing_current_asmdef_or_override_plugin_reference_is_denied(self):
        directory = self.package()
        self.asmdef(directory / "Runtime", "3rd.Current")
        plugin = write(directory / "Plugins/Managed.dll", "managed")
        self.bee(plugin)
        self.app(references=["3rd.Current"])
        self.assertIn("lacks current asmdef dependency", self.run_cli(success=False))
        self.app(overrideReferences=True, precompiledReferences=["Missing.dll"])
        self.assertIn("lacks current precompiled reference", self.run_cli(success=False))

    def test_bee_plugin_basename_cannot_replace_current_asmdef_dependency(self):
        directory = self.package()
        self.asmdef(directory / "Runtime", "3rd.Current")
        plugin = write(directory / "Plugins/3rd.Current.dll", "different plugin")
        self.app(references=["3rd.Current"])
        self.bee(plugin)
        self.assertIn("lacks current asmdef dependency", self.run_cli(success=False))

    def test_bee_nonreference_arguments_sources_outputs_and_defines_are_ignored(self):
        plugin = write(self.project / "Assets/Plugin.dll", "managed")
        self.bee(plugin.relative_to(self.project), arguments=[
            '-out:"../foreign.dll"', '-refout:"../foreign.ref.dll"', '-define:INJECTED',
            '-analyzer:"../execute.dll"', '@../nested.rsp', '"../Foreign.cs"', '-unsafe+'])
        plan, _ = self.run_cli()
        self.assertEqual(plan["sources"], [str(self.project / "Assets/App/Source.cs")])
        self.assertEqual(plan["references"], [str(plugin)])
        self.assertEqual(plan["output_name"], "App")
        self.assertNotIn("INJECTED", plan["defines"])
        self.assertFalse(plan["allow_unsafe"])
        self.assertFalse((self.base / "foreign.dll").exists())

    def test_bee_test_reference_requires_include_tests(self):
        directory = self.package()
        self.asmdef(directory / "Tests", "3rd.Tests", optionalUnityReferences=["TestAssemblies"])
        artifact = write(self.project / "Library/Bee/artifacts/current.dag/3rd.Tests.ref.dll", "test assembly")
        self.bee(artifact)
        self.assertIn("test assembly", self.run_cli(success=False))
        plan, _ = self.run_cli("--include-tests")
        self.assertEqual(plan["references"], [str(artifact)])

    def test_bee_response_symlink_to_other_checkout_is_denied(self):
        foreign = write(self.base / "other/Library/Bee/artifacts/current.dag/App.rsp", '-r:"foreign.dll"')
        local = self.project / "Library/Bee/artifacts/current.dag/App.rsp"
        local.parent.mkdir(parents=True)
        try:
            local.symlink_to(foreign)
        except OSError as exc:
            self.skipTest(f"Symlinks unavailable: {exc}")
        self.assertIn("metadata points outside", self.run_cli(success=False))

    def test_tests_in_project_ancestor_does_not_mark_production_as_test(self):
        destination = self.base / "Tests" / self.project.name
        destination.parent.mkdir()
        shutil.move(self.project, destination)
        self.project = destination
        plan, _ = self.run_cli()
        self.assertEqual(plan["assembly"], "App")
        self.assertFalse(plan["include_tests"])

    def test_tests_in_local_package_ancestor_does_not_mark_production_as_test(self):
        directory = self.base / "Tests/package"
        write(directory / "package.json", {"name": "com.local", "version": "1.0.0"})
        self.asmdef(directory / "Runtime", "Local.Runtime")
        self.manifest["com.local"] = "file:" + directory.as_posix()
        self.lock["com.local"] = {"version": self.manifest["com.local"], "source": "local", "dependencies": {}}
        self.metadata()
        plan, _ = self.run_cli("--assembly", "Local.Runtime")
        self.assertEqual(plan["assembly"], "Local.Runtime")
        self.assertFalse(plan["include_tests"])

    def test_tests_folder_relative_to_project_is_still_a_test_assembly(self):
        self.asmdef(self.project / "Assets/Tests", "App.Tests")
        self.assertIn("test assembly", self.run_cli("--assembly", "App.Tests", success=False))

    def test_default_notice_and_explicit_embedded_test_selection(self):
        directory = self.project / "Packages/com.embedded"
        self.manifest["com.embedded"] = "1.0.0"
        self.lock["com.embedded"] = {"version": "1.0.0", "source": "embedded", "dependencies": {}}
        write(directory / "package.json", {"name": "com.embedded", "version": "1.0.0"})
        self.asmdef(directory / "Tests", "3rd.Tests", optionalUnityReferences=["TestAssemblies"])
        self.metadata()
        _, notice = self.run_cli()
        self.assertIn("test assemblies are excluded unless requested with --include-tests", notice)
        self.assertIn("test assembly", self.run_cli("--assembly", "3rd.Tests", success=False))
        plan, _ = self.run_cli("--assembly", "3rd.Tests", "--include-tests")
        self.assertTrue(plan["include_tests"])
        self.assertIn("UNITY_INCLUDE_TESTS", plan["defines"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
