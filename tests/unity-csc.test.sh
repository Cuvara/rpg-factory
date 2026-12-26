#!/usr/bin/env bash
# Project-local reference resolution; fixtures never need Unity or a C# compiler.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && { pwd -W 2>/dev/null || pwd; })"
exec "${PYTHON:-python3}" -B - "$ROOT" <<'PY'
import importlib.util
from pathlib import Path
import sys
import unittest

root = Path(sys.argv[1])
spec = importlib.util.spec_from_file_location("unity_csc_tests", root / "tests/unity-csc.test.py")
fixtures = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fixtures)


class EngineReferenceTests(fixtures.ResolutionTests):
    def engine(self):
        editor = self.editor()
        module = fixtures.write(editor / "Managed/UnityEngine/UnityEngine.PropertiesModule.dll", "engine")
        fixtures.write(editor / "Managed/UnityEngine/UnityEditor.PropertiesModule.dll", "editor-init")
        return editor, module

    def test_engine_properties_aliases_use_engine_implementation(self):
        editor, module = self.engine()
        self.app(references=["Unity.Properties", "Unity.Properties.Reflection"])
        plan, _ = self.run_cli("--unity-editor", editor)
        self.assertEqual(plan["references"], [str(module.resolve())])
        self.assertEqual(plan["packages"], {})

    def test_unityengine_alias_uses_selected_editor(self):
        editor, _ = self.engine()
        module = fixtures.write(editor / "Managed/UnityEngine/UnityEngine.dll", "engine")
        self.app(references=["UnityEngine"])
        plan, _ = self.run_cli("--unity-editor", editor)
        self.assertEqual(plan["references"], [str(module.resolve())])

    def test_selected_editor_reference_assemblies_accepted_from_bee(self):
        editor, _ = self.engine()
        framework = fixtures.write(editor / "UnityReferenceAssemblies/unity-4.8-api/Facades/Example.dll", "framework")
        self.bee(framework)
        plan, _ = self.run_cli("--unity-editor", editor)
        self.assertEqual(plan["references"], [str(framework.resolve())])

    def test_engine_alias_matches_bee_module(self):
        editor, module = self.engine()
        self.app(references=["Unity.Properties.Reflection"])
        self.bee(module)
        plan, _ = self.run_cli("--unity-editor", editor)
        self.assertEqual(plan["references"], [str(module.resolve())])
        self.assertIsNotNone(plan["reference_metadata"])

    def test_engine_editor_initialization_is_not_reflection_implementation(self):
        editor, module = self.engine()
        self.app(references=["Unity.Properties.Reflection"])
        self.bee(module.parent / "UnityEditor.PropertiesModule.dll")
        self.assertIn("lacks selected Editor engine module", self.run_cli("--unity-editor", editor, success=False))

    def test_engine_alias_needs_selected_editor_module(self):
        editor, module = self.engine()
        module.unlink()
        self.dll("Unity.Properties")
        self.app(references=["Unity.Properties"])
        self.assertIn("Missing selected Editor engine module", self.run_cli("--unity-editor", editor, success=False))

    def test_engine_alias_needs_editor_even_with_stale_library(self):
        self.dll("Unity.Properties.Reflection")
        self.app(references=["Unity.Properties.Reflection"])
        self.assertIn("requires the selected Unity Editor", self.run_cli(success=False))

    def test_engine_alias_does_not_authorize_stale_package_outputs(self):
        editor, _ = self.engine()
        self.app(references=["Unity.Properties"])
        self.assertIn("removed-package", self.run_cli("--unity-editor", editor, "--reference",
                      self.dll("Unity.Properties"), success=False))

    def test_engine_alias_keeps_removed_package_denied(self):
        editor, _ = self.engine()
        self.removed()
        self.app(references=["Unity.Properties", "3rd.IAP"])
        self.assertIn("removed-package", self.run_cli("--unity-editor", editor, success=False))

    def test_engine_alias_keeps_other_properties_package_denied(self):
        editor, _ = self.engine()
        self.dll("Unity.Properties.UI")
        self.app(references=["Unity.Properties.UI"])
        self.assertIn("removed-package", self.run_cli("--unity-editor", editor, success=False))

    def test_engine_alias_preserves_current_package_asmdef(self):
        editor, module = self.engine()
        package = self.package()
        self.asmdef(package / "Runtime", "Unity.Properties")
        current = self.dll("Unity.Properties")
        self.app(references=["Unity.Properties"])
        plan, _ = self.run_cli("--unity-editor", editor)
        self.assertIn(str(current.resolve()), plan["references"])
        self.assertNotIn(str(module.resolve()), plan["references"])

    def test_engine_alias_resolves_transitive_dependencies(self):
        editor, module = self.engine()
        path = self.asmdef(self.project / "Assets/Dependency", "Dependency")
        fixtures.write(path, {"name": "Dependency", "references": ["Unity.Properties.Reflection"]})
        compiled = self.dll("Dependency")
        self.app(references=["Dependency"])
        plan, _ = self.run_cli("--unity-editor", editor)
        self.assertEqual(set(plan["references"]), {str(compiled.resolve()), str(module.resolve())})

    def test_engine_alias_respects_no_engine_references(self):
        editor, _ = self.engine()
        self.app(references=["Unity.Properties"], noEngineReferences=True)
        self.assertIn("noEngineReferences", self.run_cli("--unity-editor", editor, success=False))

    def test_engine_alias_rejects_other_editor_bee_reference(self):
        editor, module = self.engine()
        other = fixtures.write(self.base / "other-editor/Managed/UnityEngine" / module.name, "foreign")
        self.app(references=["Unity.Properties"])
        self.bee(other)
        self.assertIn("Reference denied", self.run_cli("--unity-editor", editor, success=False))

    def test_engine_alias_rejects_stale_bee_script_output(self):
        editor, _ = self.engine()
        self.app(references=["Unity.Properties"])
        self.bee(self.dll("Unity.Properties"))
        self.assertIn("removed-package", self.run_cli("--unity-editor", editor, success=False))

    def test_engine_alias_rejects_module_link_outside_selected_editor(self):
        editor, module = self.engine()
        other = fixtures.write(self.base / "other-editor" / module.name, "foreign")
        module.unlink()
        try:
            module.symlink_to(other)
        except OSError as exc:
            self.skipTest(f"Symlinks unavailable: {exc}")
        self.app(references=["Unity.Properties"])
        self.assertIn("Missing selected Editor engine module", self.run_cli("--unity-editor", editor, success=False))


class PackagePluginTests(fixtures.ResolutionTests):
    def plugin(self, root, name="Owned.Plugin", with_meta=True):
        path = fixtures.write(root / "Plugins" / (name + ".dll"), "plugin")
        if with_meta:
            fixtures.write(Path(str(path) + ".meta"),
                           "fileFormatVersion: 2\nguid: 1234567890abcdef1234567890abcdef\nPluginImporter:\n")
        return path

    def test_direct_locked_package_plugin_dependency(self):
        plugin = self.plugin(self.package())
        self.app(references=["Owned.Plugin"], overrideReferences=True)
        plan, _ = self.run_cli()
        self.assertEqual(plan["references"], [str(plugin.resolve())])

    def test_transitive_locked_package_plugin_dependency(self):
        parent = self.package("com.parent", dependencies={"com.child": "2.0.0"})
        child = self.package("com.child", "2.0.0", direct=False)
        plugin = self.plugin(child)
        path = self.asmdef(parent / "Runtime", "Parent")
        fixtures.write(path, {"name": "Parent", "references": ["Owned.Plugin"]})
        compiled = self.dll("Parent")
        self.app(references=["Parent"], overrideReferences=True)
        plan, _ = self.run_cli()
        self.assertEqual(set(plan["references"]), {str(plugin.resolve()), str(compiled.resolve())})

    def test_absent_lock_plugin_dependency_denied(self):
        self.plugin(self.package())
        self.manifest.clear()
        self.lock.clear()
        self.metadata()
        self.app(references=["Owned.Plugin"], overrideReferences=True)
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_missing_plugin_metadata_denied_for_asmdef_reference(self):
        self.plugin(self.package(), with_meta=False)
        self.app(references=["Owned.Plugin"], overrideReferences=True)
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_guid_plugin_dependency(self):
        plugin = self.plugin(self.package())
        self.app(references=["GUID:1234567890abcdef1234567890abcdef"], overrideReferences=True)
        plan, _ = self.run_cli()
        self.assertEqual(plan["references"], [str(plugin.resolve())])


class LegacyAliasTests(fixtures.ResolutionTests):
    """Reference names no asmdef carries: package aliases, engine modules, versionDefines."""

    def ref(self, name):
        return fixtures.write(self.project / "Library/Bee/artifacts/current.dag" / f"{name}.ref.dll", "ref")

    def ugui(self):
        directory = self.package("com.unity.ugui", "2.6.0")
        self.asmdef(directory / "Runtime", "UnityEngine.UI")
        return self.ref("UnityEngine.UI")

    def input_system(self):
        directory = self.package("com.unity.inputsystem", "1.19.0")
        path = self.asmdef(directory / "InputSystem", "Unity.InputSystem")
        fixtures.write(path, {"name": "Unity.InputSystem", "references": ["Unity.ugui"]})
        return self.ref("Unity.InputSystem")

    def test_legacy_package_alias_resolves_to_owner_bee_assemblies(self):
        ugui = self.ugui()
        self.app(references=["Unity.ugui"])
        self.bee(ugui)
        plan, _ = self.run_cli()
        self.assertEqual(plan["references"], [str(ugui.resolve())])

    def test_transitive_legacy_package_alias_uses_dependency_bee_metadata(self):
        ugui = self.ugui()
        inputs = self.input_system()
        self.app(references=["Unity.InputSystem"])
        self.bee(inputs, ugui)
        self.bee(ugui, assembly="Unity.InputSystem")
        plan, _ = self.run_cli()
        self.assertEqual(set(plan["references"]), {str(inputs.resolve()), str(ugui.resolve())})

    def test_transitive_legacy_alias_needs_dependency_bee_metadata(self):
        ugui = self.ugui()
        inputs = self.input_system()
        self.app(references=["Unity.InputSystem"])
        self.bee(inputs, ugui)
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_legacy_alias_denied_without_bee_metadata(self):
        self.ugui()
        self.app(references=["Unity.ugui"])
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_legacy_alias_denied_when_package_absent_from_lock(self):
        ugui = self.ugui()
        self.manifest.clear()
        self.lock.clear()
        self.metadata()
        self.app(references=["Unity.ugui"])
        self.bee(ugui)
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_legacy_alias_denied_when_owner_bee_lacks_package_assembly(self):
        self.ugui()
        self.asmdef(self.project / "Assets/Other", "Other")
        self.app(references=["Unity.ugui"])
        self.bee(self.ref("Other"))
        self.assertIn("no com.unity.ugui assemblies", self.run_cli(success=False))

    def test_unrelated_name_is_not_a_package_alias(self):
        ugui = self.ugui()
        self.app(references=["Unity.Services.Core"])
        self.bee(ugui)
        self.assertIn("removed-package", self.run_cli(success=False))

    def test_absent_assembly_of_dependency_is_ignored_only_with_its_bee_metadata(self):
        directory = self.package("com.gdk.dep")
        path = self.asmdef(directory / "Runtime", "Dep")
        fixtures.write(path, {"name": "Dep", "references": ["Absent.Package"]})
        dep = self.ref("Dep")
        self.app(references=["Dep"])
        self.bee(dep)
        self.assertIn("removed-package", self.run_cli(success=False))
        self.bee(dep, assembly="Dep")
        plan, stderr = self.run_cli()
        self.assertEqual(plan["references"], [str(dep.resolve())])
        self.assertIn("Absent.Package", stderr)

    def test_engine_module_name_resolves_to_selected_editor(self):
        editor = self.editor()
        module = fixtures.write(editor / "Managed/UnityEngine/UnityEngine.UIElementsModule.dll", "engine")
        self.app(references=["UnityEngine.UIElementsModule"])
        self.bee(module)
        plan, _ = self.run_cli("--unity-editor", editor)
        self.assertEqual(plan["references"], [str(module.resolve())])

    def test_engine_module_name_needs_bee_module_and_editor_file(self):
        editor = self.editor()
        module = fixtures.write(editor / "Managed/UnityEngine/UnityEngine.UIElementsModule.dll", "engine")
        self.app(references=["UnityEngine.UIElementsModule"])
        self.bee(fixtures.write(editor / "Managed/UnityEngine/UnityEngine.UIModule.dll", "other"))
        self.assertIn("lacks selected Editor engine module", self.run_cli("--unity-editor", editor, success=False))
        module.unlink()
        self.assertIn("removed-package", self.run_cli("--unity-editor", editor, success=False))

    def version_app(self, expression, package="com.gdk.3rd"):
        self.package()
        self.app(defineConstraints=["PKG_DEFINE"],
                 versionDefines=[{"name": package, "expression": expression, "define": "PKG_DEFINE"}])

    def test_version_defines_derive_from_locked_package_versions(self):
        for expression in ("", "1.0.0", "0.9", "[1.0.0]", "[1.0.0,2.0.0)", "(0.5,]", "[1.0,)"):
            self.version_app(expression)
            plan, _ = self.run_cli()
            self.assertIn("PKG_DEFINE", plan["defines"], expression)

    def test_version_defines_unsatisfied_or_absent_package_keeps_constraint_failing(self):
        for expression in ("1.0.1", "[2.0.0]", "[1.0.0,2.0.0)x", "(1.0.0,2.0.0)", "[0.1,1.0.0)"):
            self.version_app(expression)
            self.assertIn("ERROR", self.run_cli(success=False), expression)
        self.version_app("", package="com.gdk.absent")
        self.assertIn("Unsatisfied asmdef defineConstraint", self.run_cli(success=False))


suite = unittest.defaultTestLoader.loadTestsFromModule(fixtures)
# Load only this class's new cases; inherited fixtures already run above.
suite.addTests(EngineReferenceTests(name) for name in EngineReferenceTests.__dict__ if name.startswith("test_"))
suite.addTests(PackagePluginTests(name) for name in PackagePluginTests.__dict__ if name.startswith("test_"))
suite.addTests(LegacyAliasTests(name) for name in LegacyAliasTests.__dict__ if name.startswith("test_"))
result = unittest.TextTestRunner(verbosity=1).run(suite)
sys.exit(not result.wasSuccessful())
PY
