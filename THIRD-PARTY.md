# Third-party text

Parts of this plugin's skill text are adapted from third-party projects under the MIT License. Each entry names the
project, the files adapted, the plugin files that contain the adaptation and the license text with its copyright
line, as the license requires. Adapted pages also carry an attribution line at their top.

## scenario-labs/skills

- Project: scenario-labs/skills, https://github.com/scenario-labs/skills
- Adapted files:
  - `skills/game-engines/unity/scenario-unity-vfx/references/critique.md` (sections A, B, D)
  - `skills/game-engines/unity/scenario-unity-vfx/references/expert-notes.md`
- Adapted into:
  - `skills/vfx-graph/references/critique.md`
  - `skills/vfx/references/techniques.md`
  - `skills/vfx-graph/references/recipe-format.md` (section "Pitfalls from other VFX Graph tools"), from `references/critique.md` section F and
    `references/procedures.md` P5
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
- Adapted files:
  - `plugins/rendering-vfx/skills/particle-vfx-authoring/references/craft.md` (itself adapted from patch-gg/pixelfx,
    next entry)
- Adapted into:
  - `skills/vfx/references/techniques.md`
  - `skills/vfx-graph/references/critique.md` (lines marked [vuthelong craft])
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

## patch-gg/pixelfx

- Project: patch-gg/pixelfx, https://github.com/patch-gg/pixelfx (upstream of the vuthelong craft notes)
- Adapted files:
  - its method and craft guide, as adapted in vuthelong/unity-csharp-skills
    `plugins/rendering-vfx/skills/particle-vfx-authoring/references/craft.md`
- Adapted into:
  - `skills/vfx/references/techniques.md`
  - `skills/vfx-graph/references/critique.md` (lines marked [vuthelong craft])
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

## LucaBiada/vfxagent

- Project: LucaBiada/vfxagent, https://github.com/LucaBiada/vfxagent
- Adapted files:
  - `Packages/com.fenyce.vfxagent/Skills~/vfx-graph/SKILL.md` (lessons)
  - `Packages/com.fenyce.vfxagent/Skills~/vfx-graph/RECIPES.md` (lessons)
- Adapted into:
  - `skills/vfx-graph/references/recipe-format.md` (section "Pitfalls from other VFX Graph tools")
  - `skills/vfx/references/techniques.md` (strip index and Single Burst rows)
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

## Facts cited, no text copied

- akiojin/unity-cli, https://github.com/akiojin/unity-cli (MIT): facts from its `unity-vfx-graph` `SKILL.md`
  ("Hard Rules", "Preferred Flow"), such as a VFX Graph Custom HLSL operator taking at most four inputs, cited in
  `skills/vfx-graph/references/recipe-format.md` (section "Pitfalls from other VFX Graph tools") and `skills/vfx/references/techniques.md`.
