---json
{
  "id": "VFX-asset-001",
  "kind": "vfx-asset",
  "domain": "vfx",
  "schema_version": 2,
  "status": "approved",
  "title": "Fire bolt delivery",
  "upstream": [],
  "sources": [
    "VFX-spec-001",
    "AGEN-fire-bolt-glow-001"
  ],
  "source_uri": "Effects/FireBolt/FireBolt.vfxrecipe.json",
  "license": "proprietary",
  "provenance": "authored",
  "delivery": {
    "repo": "client",
    "path": "Effects/FireBolt/FireBolt.vfx"
  },
  "authors": [
    {
      "kind": "agent",
      "id": "author"
    }
  ],
  "acceptance": [],
  "trace": [],
  "spec": {
    "engine": "Unity",
    "asset_path": "Effects/FireBolt/FireBolt.vfx",
    "hash": "0e626d54484d79bacb45a4a639b1ec80f8e2a8eb",
    "stats": {
      "android": {
        "particles": 300,
        "overdraw": 0,
        "draw_calls": 0,
        "ms": 0
      }
    },
    "checks": [
      "vfx-lint"
    ],
    "critique": {
      "path": "Captures/FireBolt/seed-1234-gameplay-dusk/critique.json",
      "sha256": "8683dbd0e7e7cc4adf4743890fff38cd4ef0ee2858b00166fa3d3acd42728a1d"
    },
    "lint": {
      "state": "WARN",
      "report_hash": "69d2e67e66f8c4e9276d07ce8c26102bb65ba55d51caff2fe5321aa63277ce3c"
    },
    "capture": {
      "stats_hash": "5209316b32db414bb385c8898e42502a1e2db1c5e7e4ed3ad51baba24a83897a",
      "seed": 1234,
      "alive_peak": 300
    }
  },
  "source_rev": "0000000000000000000000000000000000000000"
}
---
