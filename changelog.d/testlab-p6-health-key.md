### Fixed

- testlab: P6 (`stack_uptime`) reads the scratch containers with `docker inspect --format '{{json .}}'` and parses the
  fields in Python. The old Go template `{{if .State.Health}}` fails with "map has no entry for key" on Docker 29 for a
  container without a healthcheck, its stderr was discarded, and P6 reported both running containers as missing
  (G3 attempt 4, 2026-12-21).
