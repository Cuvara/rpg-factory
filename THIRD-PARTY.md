# Third-party text

Parts of this plugin's skill text are adapted from third-party projects under the MIT License. Each entry names the
project, the commit, the files adapted with their SHA-256, the plugin files and sections that contain the adaptation, and
the license text with its copyright line, as the license requires. Adapted pages also name their source, commit and
license where they use it. Sources were read at the pinned commit as untrusted data and never run; SHA-256 is of the file
as fetched. Adapted passages are rewritten into this plugin's terms (com.cuvara.vfx recipe builder, vfx-style profile,
capture stats); scripts of the sources are described, never copied.

## scenario-labs/skills

- Project: scenario-labs/skills, https://github.com/scenario-labs/skills
- Commit: 0a105d211a153584e697583b1f33d3562bcd6ab9
- Adapted files:
  - `skills/game-engines/godot/scenario-godot-vfx/references/critique.md`, SHA-256 `376296cd4cc1d3afb42d50ed58a75b74aabb05ab1c52f9c7687a8e5956710922`
  - `skills/game-engines/unreal/scenario-unreal-vfx/references/expert-notes.md`, SHA-256 `9882484bd98f79c079408923f59e1c807f2df9fd6f1837f985ab611aef0f7259`
  - `skills/game-engines/unity/scenario-unity-vfx/references/critique.md (sections A, B, D, F; earlier import; hash is of the file at 0a105d2)`, SHA-256 `57868eb2cf25abc3df9d99427038b689890b99a1a4718d1a73a5faa0d2b57f51`
  - `skills/game-engines/unity/scenario-unity-vfx/references/expert-notes.md (earlier import; hash is of the file at 0a105d2)`, SHA-256 `92bfa9c20911601576e13e60b43c23f20c1495e2b6f91f42417a06df012ab187`
  - `skills/game-engines/unity/scenario-unity-vfx/references/procedures.md (P5; earlier import; hash is of the file at 0a105d2)`, SHA-256 `6461959fbc508cc4ccba47b110f2326a5ba29017634c110021deff10054bb6da`
- Adapted into:
  - `skills/vfx-graph/references/critique.md`: three-part structure; Part 1 Numbers (D3, D7-D9); Part 2 frame set and rows A3, A5-A8, B3, B15, B16; Part 3 Honesty (C-23, C-24); sections A, B, D from the Unity critique
  - `skills/vfx/references/style-profile.md`: section "Style bible" (from the Unreal expert notes)
  - `templates/vfx/vfx-style.md`: spec.notes Style bible pointer and timing.dissipation.max
  - `skills/vfx/references/techniques.md`: expert-notes citations (SC)
  - `skills/vfx-graph/references/recipe-format.md`: section "Pitfalls from other VFX Graph tools"
- Note: The original import of the three Unity files predates commit recording. Their hashes are of the files at the pinned commit 0a105d2, not proof of the exact text first imported.
- License: MIT

```text
MIT License

Copyright (c) 2026 Scenario Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## vuthelong/unity-csharp-skills

- Project: vuthelong/unity-csharp-skills, https://github.com/vuthelong/unity-csharp-skills
- Commit: 4beee0f34a51b715cb36ae0d1bb3517863f3b4df
- Adapted files:
  - `plugins/rendering-vfx/skills/unity-vfx-graph/SKILL.md`, SHA-256 `6499c30f6211e53fa827c79e55836894d0ae7fd61661158c77d60c25da74a220`
  - `plugins/rendering-vfx/skills/unity-vfx-graph/references/graph-authoring.md`, SHA-256 `473ae39aa795dd737594a5552912a63200e63f69a9402b8285473ef7a08a85be`
  - `plugins/rendering-vfx/skills/unity-vfx-graph/references/csharp-api.md`, SHA-256 `bc7847904bea077e83845b9ebf09f6e35c28c9c9b611f14a4141b85fbdec180a`
  - `plugins/rendering-vfx/skills/particle-vfx-authoring/SKILL.md`, SHA-256 `5a8ecbecb48c636d3ef355e21995fe3d7655f53fe9c4664af15edcd62109c904`
  - `plugins/rendering-vfx/skills/particle-vfx-authoring/references/spec.md`, SHA-256 `393301762d809acaa48b25f24ee8fce37f98a9d9e1d19d836a7dbb323a54f21c`
  - `plugins/rendering-vfx/skills/particle-vfx-authoring/references/texgen.md`, SHA-256 `2b8e6543b273894ccd0efe957fed3a35f0587f7e481fefa76c07a8f04d24a804`
  - `plugins/rendering-vfx/skills/particle-vfx-authoring/references/craft.md`, SHA-256 `10d69953e223d5a6de9eea9a11f8b190da6c7c0fbe100555eea94730b85ee5c9`
  - `plugins/rendering-vfx/skills/unity-texture-import/SKILL.md`, SHA-256 `f703c9b67b55bc32280bdf5e7ffb6230fca618b937a22edb1b77ea4f3c6acb9f`
  - `plugins/rendering-vfx/skills/optimize-3d-rendering/references/quality-tiers-mobile.md`, SHA-256 `b6b42bf6e9280e0d5140eefb3ea4ad4735caf7cddd2e008512374c980c48f7d8`
- Adapted into:
  - `skills/vfx-graph/references/recipe-format.md`: section "VFX Graph rules" (rules, symptom-cause-fix, performance, authoring recipes, from unity-vfx-graph SKILL.md and graph-authoring.md) and section "Runtime API" (csharp-api.md and "Driving from C#"); its "do not script graph edits" line is not adopted
  - `skills/vfx/references/techniques.md`: Authoring method (SKILL.md, spec.md), Texture technique (texgen.md, unity-texture-import), Budgets and mobile gates (quality-tiers-mobile.md), the bar, per-particle and budget fix tables (craft.md)
  - `skills/vfx-graph/references/critique.md`: lines marked [vuthelong craft] and [vuthelong mobile]: A7, B15, B16, E Budget, "Fix for a frame FAIL"
- Note: Its unity-vfx-graph SKILL.md names its own sources, a5c-ai/babysitter and AlexeyPerov/Unity-Open-MCP; its craft.md is adapted from patch-gg/pixelfx (entries below). Its scripts (vfxgen, texgen.py) are Shuriken tools: described, never copied.
- License: MIT

```text
MIT License

Copyright (c) 2026 vuthelong

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## andthattoo/unreal-vfx-skill

- Project: andthattoo/unreal-vfx-skill, https://github.com/andthattoo/unreal-vfx-skill
- Commit: 17071e494ddde8391b2108b9249c443ae26358ac
- Adapted files:
  - `references/effect-recipes.md`, SHA-256 `dcdf85bf232425e61bbd91184280d030dc2a9a0715b7a1d4ae3cbf0f42d2f9c5`
  - `scripts/vfx_tex.py`, SHA-256 `83fdc386dba852c0c71a34563056fd746dcefcde5b1ddcc9c2ce1c9ff3517f48`
- Adapted into:
  - `skills/vfx/references/techniques.md`: section "Layer table and timing rules (any family)": layer table, Per-particle tricks, Material tricks, Starting values per effect, Timing rules, Budgets and mobile gates; Texture technique (vfx_tex.py, described)
- Note: Niagara terms are translated to VFX Graph. vfx_tex.py is described as a technique, never copied as code to run.
- License: MIT

```text
MIT License

Copyright (c) 2026 andthattoo

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## LucaBiada/vfxagent

- Project: LucaBiada/vfxagent, https://github.com/LucaBiada/vfxagent
- Commit: 2deebcadaea7a15b168ecb07de22f6c4c04021d2
- Adapted files:
  - `Packages/com.fenyce.vfxagent/Skills~/vfx-graph/SKILL.md (section Lessons)`, SHA-256 `026320a6a1614d98fb120c63edf82a749e22c618517bad3049925fbfee515268`
  - `Packages/com.fenyce.vfxagent/Skills~/vfx-graph/RECIPES.md`, SHA-256 `43554593965e11340df28913bdc283ed2d319107a6ea12a8dd7d1c48c6e6f811`
- Adapted into:
  - `skills/vfx-graph/references/recipe-format.md`: section "VFX Graph rules" (lessons as rows `vfa-skill`; techniques that survived a real project from `vfa-rec`) and "Pitfalls from other VFX Graph tools"
  - `skills/vfx/references/techniques.md`: strip index and Single Burst rows (VA)
- License: MIT

```text
MIT License

Copyright (c) 2026 Luca Biada - Fenyce

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## akiojin/unity-cli

- Project: akiojin/unity-cli, https://github.com/akiojin/unity-cli
- Commit: 91fb3b536c16525b67e30afd2621ab9f4845d40d
- Adapted files:
  - `.claude-plugin/plugins/unity-cli/skills/unity-vfx-graph/references/runtime-checklist.md`, SHA-256 `40121463837d4582fa22d7ecc86dbe2cf3a999e941da97945041ac6eddbe13ef`
- Adapted into:
  - `skills/vfx-graph/references/recipe-format.md`: section "VFX Graph rules", subsection "Runtime verification checklist" (`aki-rt`); section "Pitfalls from other VFX Graph tools" (facts)
- Note: Earlier facts cited from its unity-vfx-graph SKILL.md ("Hard Rules", "Preferred Flow"; for example a Custom HLSL operator takes at most four inputs) are facts, not copied text, and that file is not hashed here.
- License: MIT

```text
MIT License

Copyright (c) 2024-2026 unity-cli Contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## patch-gg/pixelfx

- Project: patch-gg/pixelfx, https://github.com/patch-gg/pixelfx
- Commit: not fetched (the text reached the plugin through the source named in the note)
- Adapted files:
  - `its method and craft guide, as adapted in vuthelong/unity-csharp-skills plugins/rendering-vfx/skills/particle-vfx-authoring/references/craft.md`
- Adapted into:
  - `skills/vfx/references/techniques.md`: the bar, Look judge fix, element palettes, per-particle tricks
  - `skills/vfx-graph/references/critique.md`: lines marked [vuthelong craft]
- Note: Upstream of the vuthelong craft notes. Its text reaches the plugin only through vuthelong/unity-csharp-skills craft.md at the commit above. License text: that repository's licenses/PIXELFX-MIT.txt, SHA-256 0a77565a50c3462831244452f129c38d2adc4fd07897cbeba8adc943f958604e.
- License: MIT

```text
MIT License

Copyright (c) 2026 Patch
Copyright (c) 2026 Hugo Duprez

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## a5c-ai/babysitter

- Project: a5c-ai/babysitter, https://github.com/a5c-ai/babysitter
- Commit: not fetched (the text reached the plugin through the source named in the note)
- Adapted files:
  - `rules as carried in vuthelong/unity-csharp-skills plugins/rendering-vfx/skills/unity-vfx-graph/SKILL.md`
- Adapted into:
  - `skills/vfx-graph/references/recipe-format.md`: section "VFX Graph rules" (rows tagged `vu-skill`)
- Note: Named as a source in the front matter of vuthelong unity-vfx-graph/SKILL.md; its text reaches the plugin only through that file. License text: vuthelong repository licenses/BABYSITTER-MIT.txt, SHA-256 b77792697e7a44678e90496faf096860841f50c688f9d45469e45ca85a2c9e57.
- License: MIT

```text
MIT License

Copyright (c) 2025 A5C AI

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## AlexeyPerov/Unity-Open-MCP

- Project: AlexeyPerov/Unity-Open-MCP, https://github.com/AlexeyPerov/Unity-Open-MCP
- Commit: not fetched (the text reached the plugin through the source named in the note)
- Adapted files:
  - `rules as carried in vuthelong/unity-csharp-skills plugins/rendering-vfx/skills/unity-vfx-graph/SKILL.md`
- Adapted into:
  - `skills/vfx-graph/references/recipe-format.md`: section "VFX Graph rules" (rows tagged `vu-skill`)
- Note: Named as a source in the front matter of vuthelong unity-vfx-graph/SKILL.md; its text reaches the plugin only through that file. License text: vuthelong repository licenses/UNITY-OPEN-MCP-MIT.txt, SHA-256 9268a0bd4c7eb68b90b2b91999094fc7761653aec4e104eab8eb8594acd2d893.
- License: MIT

```text
MIT License

Copyright (c) 2024-2026 Alexey Perov

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Cited, not copied

- Unity-Technologies/skills (https://github.com/Unity-Technologies/skills) is under the Unity Companion License, not
  MIT. The plugin cites it by name and never copies its text.
- Unity manual pages are cited by URL only.
