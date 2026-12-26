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

    def test_git_cache_requires_locked_hash(self):
        directory = self.package(version="https://example.invalid/pkg.git#main", source="git",
                                 suffix="abcdef012345", hash="abcdef0123456789012345678901234567890123")
        plan, _ = self.run_cli()
        self.assertEqual(Path(plan["packages"]["com.gdk.3rd"]), directory)
        directory.rename(directory.with_name("com.gdk.3rd@012345abcdef"))
        self.assertIn("0 exact cache matches", self.run_cli(success=False))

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
