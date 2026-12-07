---json
{
  "id": "VFX-style-001",
  "kind": "vfx-style",
  "domain": "vfx",
  "schema_version": 2,
  "status": "draft",
  "title": "Project VFX style profile",
  "binding_values": true,
  "upstream": [],
  "sources": [],
  "authors": [
    {
      "kind": "agent",
      "id": "author"
    }
  ],
  "acceptance": [
    {
      "id": "AC-1",
      "text": "Palette, HDR bands, timing ratios, texture conventions, outputs and budgets match the approved art direction",
      "verify": "review"
    },
    {
      "id": "AC-2",
      "text": "Every effect of the project lints against this profile with vfx-lint",
      "verify": "test"
    }
  ],
  "trace": [],
  "spec": {
    "purpose": "TBD: the game, its art direction and the effects this profile covers",
    "assetgen_style": "realistic-pbr",
    "vfx_graph": "17.6",
    "palette": {
      "hue_tolerance_degrees": 15,
      "elements": {
        "fire": {
          "colors": {
            "core": "#FFE2A8",
            "body": "#FF8A2A",
            "edge": "#C8321E"
          },
          "ramp": [
            "core",
            "body",
            "edge"
          ],
          "saturation_order": [
            "core",
            "body",
            "edge"
          ],
          "color_budget": {
            "dominant": {
              "color": "body",
              "share": 60
            },
            "secondary": {
              "color": "edge",
              "share": 30
            },
            "accent": {
              "color": "core",
              "share": 10
            }
          }
        }
      }
    },
    "hdr_intensity": {
      "primary": {
        "min": 1.0,
        "max": 4.0
      },
      "secondary": {
        "min": 0.5,
        "max": 2.5
      },
      "ambient": {
        "min": 0.0,
        "max": 1.0
      },
      "order": [
        "primary",
        "secondary",
        "ambient"
      ]
    },
    "timing": {
      "anticipation": {
        "min": 0.0,
        "max": 0.25
      },
      "impact": {
        "min": 0.1,
        "max": 0.4
      },
      "dissipation": {
        "min": 0.35,
        "max": 0.5
      },
      "sum_tolerance_seconds": 0.05,
      "max_dissipation_to_build_up_ratio": 1
    },
    "textures": {
      "max_size": 512,
      "flipbook_grids": [
        "4x4",
        "8x8"
      ],
      "channel_packing": {},
      "color_space": "srgb",
      "linear_textures": []
    },
    "outputs": {
      "types": [
        "VFXPlanarPrimitiveOutput"
      ],
      "blend_modes": [
        "Additive",
        "AlphaPremultiplied"
      ],
      "shaders": [
        "Hidden/VFX/*"
      ]
    },
    "budgets": {
      "android": {
        "max_alive_particles": 2000,
        "max_systems": 4,
        "max_texture_memory_bytes": 4194304
      }
    },
    "capture": {
      "camera": "gameplay",
      "lighting": "dusk",
      "seed": 1234
    },
    "layer_count": {
      "primary": {
        "min": 4,
        "max": 7
      },
      "secondary": {
        "min": 2,
        "max": 4
      },
      "ambient": {
        "min": 1,
        "max": 2
      }
    },
    "value_structure": {
      "min_core_to_fringe_ratio": 1.5
    },
    "white_reserved": {
      "max_near_white_fraction": 0.02,
      "max_outside_core_fraction": 0
    },
    "value_bands": [
      {
        "name": "dark",
        "min": 0.05,
        "max": 0.35
      },
      {
        "name": "mid",
        "min": 0.35,
        "max": 0.7
      },
      {
        "name": "light",
        "min": 0.7,
        "max": 0.95
      }
    ],
    "brightness_area": {
      "primary": {
        "max": 0.25
      },
      "secondary": {
        "max": 0.12
      },
      "ambient": {
        "max": 0.05
      }
    },
    "perf_budgets": {
      "android": {
        "High": {
          "max_gpu_ms_p95": 2.0,
          "max_overdraw_p99": 6
        },
        "Medium": {
          "max_gpu_ms_p95": 1.5,
          "max_overdraw_p99": 4
        },
        "Low": {
          "max_gpu_ms_p95": 1.0,
          "max_overdraw_p99": 3
        }
      }
    },
    "golden": {
      "max_histogram_distance": 0.25,
      "dir": "../golden"
    },
    "notes": [
      "Style bible: see skills/vfx/references/style-profile.md section Style bible (scenario-labs/skills expert notes, MIT, commit 0a105d2; THIRD-PARTY.md). Replace each TBD line below with the project's value, or delete the line; a profile goes to review with no TBD left.",
      "Measured fields: layer_count, value_structure, white_reserved, value_bands, brightness_area, perf_budgets and golden are starting values with no measured capture behind them. Tune each against the first approved effects, set one value per platform and quality tier you ship, and add golden anchors under vfx/golden/; delete a field you will not grade (its lint row is then NOT_AVAILABLE).",
      "Pillars: TBD three concrete, observable pillars of the game's effect look, one sentence each that a reviewer answers yes or no on a frame (not 'stylized' or 'realistic').",
      "Palette values: TBD no palette colour is #FFFFFF or #000000 or a 255 channel at full saturation; near white, never white; white is reserved for UI. Review: value_bands and white_reserved grade the capture, not the palette hex values.",
      "Brightness tiers: TBD name the effects of each tier: ambient (idle), secondary (basic, defensive), primary (damaging, game changer, ultimate); the frequent effects are dimmer. Review: the copy count on screen.",
      "Core and fringe: TBD per element assign colors roles core (lightest, least saturated, highest intensity of its tier), body (main colour) and edge (saturated fringe); name the dark saturated halo colour if the element has one. palette.elements.<name>.saturation_order declares increasing spatial saturation core <= body <= edge. Review: actual colour saturation and spatial role placement; value_structure grades the core against the fringe on the capture.",
      "Over-life ramp: palette.elements.<name>.ramp lists colour names in temporal birth-to-death order. The example fire ramp starts hot at core, cools through body and dies at edge; these names also label spatial roles, whose placement is described separately above.",
      "60/30/10: palette.elements.<name>.color_budget names each role with color and share; the fixed numeric shares dominant 60, secondary 30 and accent 10 sum to 100. Review: colours resolve in the element, measured coverage matches the shares and the accent sits near the focal point.",
      "Timing: timing.max_dissipation_to_build_up_ratio = 1 declares dissipation <= build-up (anticipation + impact); smaller values tighten it. The example dissipation cap of 0.5 also supports the relation for the three profile phases. Review actual durations and any extra phases; schema does not compare sibling phase values.",
      "Blow-out: no stacked additive duplicates; saturation comes from an alpha-blended layer behind the additive core, which is why outputs.blend_modes allows Additive and AlphaPremultiplied. Review: duplicates inside the layer_count band, popcorning and spawn order.",
      "HDR order: hdr_intensity.order declares primary > secondary > ambient; the example numeric bands overlap intentionally. Review measured tier brightness; schema validates the declared order, not numeric inequalities across bands."
    ]
  }
}
---
