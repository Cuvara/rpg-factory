---json
{
  "id": "VFX-style-001",
  "kind": "vfx-style",
  "domain": "vfx",
  "schema_version": 2,
  "status": "approved",
  "title": "Fixture project VFX style profile",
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
    "purpose": "Fixture style profile for the vfx-production suite: a realistic-style project whose fire-burst effect passes every lint rule.",
    "assetgen_style": "realistic-pbr",
    "vfx_graph": "17.6",
    "palette": {
      "hue_tolerance_degrees": 15,
      "elements": {
        "fire": {
          "colors": {
            "ember_core": "#FFE2A8",
            "flame_orange": "#FF8A2A",
            "deep_red": "#C8321E",
            "smoke": "#3A3430"
          },
          "ramp": [
            "ember_core",
            "flame_orange",
            "deep_red",
            "smoke"
          ]
        },
        "lightning": {
          "colors": {
            "arc_white": "#F2F6FF",
            "arc_blue": "#6FA8FF",
            "arc_violet": "#7A4DFF"
          },
          "ramp": [
            "arc_white",
            "arc_blue",
            "arc_violet"
          ]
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
      }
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
        "max": 0.8
      },
      "sum_tolerance_seconds": 0.05
    },
    "textures": {
      "max_size": 512,
      "flipbook_grids": [
        "2x2",
        "4x4",
        "8x8"
      ],
      "channel_packing": {
        "mask": {
          "r": "shape",
          "g": "noise",
          "b": "erosion",
          "a": "alpha"
        }
      },
      "color_space": "srgb",
      "linear_textures": [
        "*_Mask.png",
        "*_Noise.png",
        "*_Flow.png"
      ]
    },
    "outputs": {
      "types": [
        "VFXPlanarPrimitiveOutput",
        "VFXQuadStripOutput"
      ],
      "blend_modes": [
        "Additive",
        "AlphaPremultiplied",
        "Alpha"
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
      },
      "webgl": {
        "max_alive_particles": 3000,
        "max_systems": 4,
        "max_texture_memory_bytes": 4194304
      },
      "windows": {
        "max_alive_particles": 10000,
        "max_systems": 8,
        "max_texture_memory_bytes": 16777216
      }
    },
    "capture": {
      "camera": "gameplay",
      "lighting": "dusk",
      "seed": 1234
    },
    "layer_count": {
      "primary": {
        "min": 3,
        "max": 6
      },
      "secondary": {
        "min": 2,
        "max": 4
      },
      "ambient": {
        "min": 1,
        "max": 3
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
        "name": "shadow",
        "min": 0.1,
        "max": 0.3
      },
      {
        "name": "mid",
        "min": 0.3,
        "max": 0.65
      },
      {
        "name": "light",
        "min": 0.65,
        "max": 0.92
      }
    ],
    "brightness_area": {
      "primary": {
        "max": 0.08
      },
      "secondary": {
        "max": 0.05
      },
      "ambient": {
        "max": 0.02
      }
    },
    "perf_budgets": {
      "android": {
        "Medium": {
          "max_gpu_ms_p95": 1.5,
          "max_overdraw_p99": 4
        },
        "Low": {
          "max_gpu_ms_p95": 1.0,
          "max_overdraw_p99": 3
        }
      },
      "windows": {
        "High": {
          "max_gpu_ms_p95": 1.0,
          "max_overdraw_p99": 6
        },
        "Medium": {
          "max_gpu_ms_p95": 0.8,
          "max_overdraw_p99": 5
        },
        "Low": {
          "max_gpu_ms_p95": 0.6,
          "max_overdraw_p99": 4
        }
      }
    },
    "golden": {
      "max_histogram_distance": 0.25,
      "dir": "../golden"
    },
    "notes": [
      "Fire reads warm at the core and cools to smoke; keep the smoke below the bloom threshold."
    ]
  }
}
---
