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
      "sha256": "240762dfbb60ac94cba81b8ca34493b7de6279e9f49236d486b45eadc2c5c5e5"
    },
    "lint": {
      "state": "WARN",
      "report_hash": "d3fb694ba6d934508b2dd318d2f5ae3ff5e0b1ca7ca6f17a2ecf76741a4d2254"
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
