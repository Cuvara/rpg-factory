# External stack (`--stack-mode external`)

How the lab isolates the scratch stack it runs on an external stack host from the developer's own deploy
configuration.

Applies to `--stack-mode external` only. Local mode is unchanged. These are safety rules.

- **The shared `.env` is never read or copied.** The lab runs `stack.sh --scratch` in a lab-owned copy, `<stack_remote_dir>/backend/.testlab-deploy`. It refreshes the copy from `backend/deploy` with `tar`, excluding `.env`, `.env.scratch` and every other `.env.*` file except `.env.example`.
- **Scratch secrets.** The copy's `.env` is the copied `.env.example` (mode 600). The lab's generated `JWT_SECRET` and `JOIN_TOKEN_SECRET` reach the stack through `STACK_SCRATCH_EXTRA_ENV`.
- **Fail closed.** The lab refuses to set up the stack when the copy is a symlink to `deploy` or the same directory as `deploy`, when `.env.example` is missing, or when `stack.sh` names `deploy/.env` by path.
- **Nakama readiness probe.** The probe tries `http` first, then `https` without certificate verification. The scratch Nakama uses a self-signed certificate. Verification is off for the scratch stack only.
- **Teardown.** The lab runs `stack.sh --scratch --wipe down` in the copy, which removes the `rpg-mmo-scratch` volumes. It then removes `.env`, `.env.scratch`, `.testlab-extra.env`, the trace override and the trace files from the copy.
- **Refresh rules.** The refresh is additive: a file deleted from `backend/deploy` stays in the copy. The Nakama plugin
  `modules/nakama.so` is extracted with `tar --keep-newer-files`: a plugin the lab built in the copy survives a refresh,
  and a newer plugin built in the checkout replaces it. `tls/certs` is copied (a TLS scratch stack needs it; the copy root
  is mode 0700).
- **No reuse across layouts.** `state-external.json` records the deploy directory the stack was started from. A stack
  started by an older lab from `backend/deploy` is not reused: the lab brings the stack up again from the copy.
