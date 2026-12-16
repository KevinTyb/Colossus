# Vendored packages

Third-party code copied into the repo instead of installed through Wally, so CI and
Rojo builds need no package step. Not formatted, linted or type-checked by CI.

| Package | Version | Source | Licence |
| --- | --- | --- | --- |
| ProfileStore | 1.0.3 (commit 45c9847) | https://github.com/MadStudioRoblox/ProfileStore | Apache 2.0, see `ProfileStore.LICENSE` |

Rojo maps this folder to `ServerScriptService.Vendor`, so it never reaches clients.

To update: replace `ProfileStore.luau` with the new release and update the table above.
