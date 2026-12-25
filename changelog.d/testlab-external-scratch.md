### Fixed

- **Testlab external stack never reads the shared `.env`.** `--stack-mode external` now runs `stack.sh --scratch` in a
  lab-owned copy `<stack_remote_dir>/backend/.testlab-deploy`, refreshed from `backend/deploy` with `tar` that excludes
  `.env`, `.env.scratch` and every other `.env.*` file except `.env.example`. The copy's `.env` is the copied
  `.env.example` (mode 600), and the lab's generated `JWT_SECRET` and `JOIN_TOKEN_SECRET` arrive through
  `STACK_SCRATCH_EXTRA_ENV`. The lab fails closed when the copy is a symlink to or the same directory as `deploy`, when
  `.env.example` is missing, or when `stack.sh` names `deploy/.env` by path.
- **Testlab Nakama readiness probe handles a TLS scratch Nakama.** The probe tries `http`, then `https` without
  certificate verification (self-signed scratch certificate, scratch stack only).
- **Testlab external teardown removes scratch state.** It runs `stack.sh --scratch --wipe down` in the copy (removes the
  `rpg-mmo-scratch` volumes) and deletes `.env`, `.env.scratch`, `.testlab-extra.env`, the trace override and the trace
  files from the copy.
