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


suite = unittest.defaultTestLoader.loadTestsFromModule(fixtures)
# Load only this class's new cases; inherited fixtures already run above.
suite.addTests(EngineReferenceTests(name) for name in EngineReferenceTests.__dict__ if name.startswith("test_"))
result = unittest.TextTestRunner(verbosity=1).run(suite)
sys.exit(not result.wasSuccessful())
PY
