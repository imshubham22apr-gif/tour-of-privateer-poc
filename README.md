# Tour of Privateer POC

A standalone, token-free **Tour of Privateer** proof-of-concept for newcomers and plugin authors, created as part of the Winter 2027 Tour of Privateer mentorship preparation.

## 1. Purpose, Audience & Learning Outcomes
- **Audience**: Newcomers running Privateer plugins via the `pvtr` CLI (**Path A**) and new plugin authors building plugins with `privateer-sdk` (**Path B**).
- **Learning outcomes**:
  - Build and run pinned `pvtr` locally without a `grc.store` account or token.
  - Understand `targets` configuration, local plugin installation, output files, and CLI exit codes (`0`, `1`, `3`, `4`).
  - Generate a plugin from a Gemara `ControlCatalog` using pinned templates, implement a deterministic assessment step, run unit tests, and compare passing vs. failing runs.

## 2. Two-Path Overview

```mermaid
flowchart LR
  A["Path A: pvtr CLI"] -->|"install --local & run"| B["sample-config.yml (targets: local-demo)"]
  C["sample-catalog.yaml (Gemara ControlCatalog)"] -->|"pvtr generate-plugin --local-templates"| D["Path B: privateer-sdk Plugin"]
  D -->|"go test & go build"| A
```

## 3. Repository Structure

| File | Purpose |
| --- | --- |
| [index.html](index.html) | Tour overview, prerequisites, network boundary, and pinned baselines |
| [path-a-cli.html](path-a-cli.html) | Path A: Build `pvtr`, install `local-demo`, run, and read results |
| [path-b-sdk.html](path-b-sdk.html) | Path B: Generate plugin from catalog, edit step, test, build, and run |
| [styles.css](styles.css) | Self-contained, accessible stylesheet (no external assets or scripts) |
| [sample-catalog.yaml](sample-catalog.yaml) | Minimal Gemara `ControlCatalog` (`gemara-version: v1.0.0`) |
| [sample-config.yml](sample-config.yml) | Passing target configuration (`outcome: pass`) |
| [sample-config-fail.yml](sample-config-fail.yml) | Failing target configuration (`outcome: fail`) |
| [pinned-sources.json](pinned-sources.json) | Exact pinned commits for `pvtr`, `privateer-sdk`, and `plugin-generator-templates` |
| [verify-tour.ps1](verify-tour.ps1) | Multi-stage verification harness (content checks, tour demo, optional upstream E2E/unit) |
| [DESIGN.md](DESIGN.md) | Architecture and verification design note |

## 4. Prerequisites & Verified Versions
- **OS**: Windows (tested on Windows 11, PowerShell 5.1)
- **Git**: `2.51.0.windows.1`
- **Go**: `1.27.4 windows/amd64` (verified with `.\verify-tour.ps1 -RunTourDemo`)
- **Pinned upstream refs**:
  - `privateerproj/pvtr`: `8c9a1ffb0da30ee5715700f370bcb845bc0463b8`
  - `privateerproj/privateer-sdk`: `f497995fc7b59cc7f8c305da1e3794f9c2105c8d`
  - `privateerproj/plugin-generator-templates`: `2a07f2b244bee827223ab5b9024f27e614790e25`

## 5. Clean Clone Setup (Windows PowerShell)

```powershell
git clone https://github.com/imshubham22apr-gif/tour-of-privateer-poc.git
cd tour-of-privateer-poc
.\verify-tour.ps1
```

## 6. Path A Walkthrough (CLI)
1. Bootstrap and build `pvtr.exe` into `.cache\bin\pvtr.exe` from the pinned commit.
2. Inspect `sample-config.yml` (`targets:` -> `local-demo` -> `config.outcome: pass`).
3. Install the locally built plugin: `.\.cache\bin\pvtr.exe install --local .\.cache\bin\local-demo.exe`
4. List installed plugins: `.\.cache\bin\pvtr.exe list --installed`
5. Run: `.\.cache\bin\pvtr.exe run --config .\sample-config.yml --write-directory .\.cache\output --output json`
6. Read `.cache\output\local-demo\local-demo.json`.

## 7. Path B Walkthrough (SDK)
1. Generate plugin from `sample-catalog.yaml` with `--local-templates .\.cache\plugin-generator-templates`.
2. Inspect `data/data_collection.go`, `evaluation_plans/reusable_steps/steps.go`, `evaluation_plans/`, and `main.go`.
3. Run unit tests (`go test -count=1 ./...`) and build `.\.cache\bin\local-demo.exe`.
4. Install locally and run both `sample-config.yml` (exit `0`) and `sample-config-fail.yml` (exit `1`).

## 8. Expected Output & Exit Codes
- `0` (**Passed**): All applicable controls passed.
- `1` (**Failed / Needs Review / Unknown**): Assessment completed, but at least one control did not pass.
- `3` (**Plugin/Loader/Panic Error**): Plugin execution failed.
- `4` (**Config/Missing Plugin Error**): CLI or configuration setup error.

## 9. Verification Commands
- **POC content checks (offline, no Go required)**:
  ```powershell
  .\verify-tour.ps1
  ```
- **Full Tour Demo (requires Go on `PATH` and network for Go modules)**:
  ```powershell
  .\verify-tour.ps1 -RunTourDemo
  ```
- **Optional pinned upstream `TestLocalPlugin` E2E**:
  ```powershell
  .\verify-tour.ps1 -RunUpstreamE2E
  ```

## 10. Troubleshooting
- **`go` not found on `PATH`**: Install Go `1.27.4+` and ensure `go version` succeeds.
- **`pvtr generate-plugin` exits `3`**: Usually caused by missing `go`, offline `go mod tidy`, or invalid Gemara catalog fields.
- **Known Windows upstream unit test issue**: In `pvtr` `./cmd/...`, `TestDoctorCheckWriteDirectory/exists` is a known Windows-specific failure; `verify-tour.ps1 -RunUpstreamUnit` reports it honestly without hiding it.

## 11. Security & Scope Notes
- Uses a local deterministic fixture only; makes no host changes, no `grc.store` calls, and no plugin publishing/signing.
- Do not treat the sample assessment output as a real security evaluation.

## 12. Accessibility & Platform Support
- Static HTML/CSS with semantic landmarks, skip link, keyboard focus outlines, proper heading hierarchy, and horizontal scroll on `<pre>` blocks.
- Tested on Windows PowerShell 5.1.

## 13. Known Limitations
- External newcomer usability testing has not been conducted; no usability metrics are claimed.
- Live verification on Windows (`go1.27.4 windows/amd64`): `.\verify-tour.ps1 -RunTourDemo` passed (exit `0`, generated `.cache\output\local-demo\local-demo.json`); `.\verify-tour.ps1 -RunUpstreamUnit` reported the known Windows-specific `TestDoctorCheckWriteDirectory/exists` failure (exit `1`); `.\verify-tour.ps1 -RunUpstreamE2E` failed upstream on Windows with `Error loading catalog: no contents found in directory: data\catalogs` (exit `1`).

## 14. Pinning & Verification Date
- Verified static content and pinned clones on **2026-12-14**.
- To update pins, edit `pinned-sources.json` and update the commit SHAs in `index.html`, `path-a-cli.html`, `path-b-sdk.html`, and `DESIGN.md`.

## 15. Maintainer Notes
- Keep CLI flags, config keys (`targets`), and output paths synchronized across `path-a-cli.html`, `path-b-sdk.html`, `verify-tour.ps1`, and `README.md`.
- Never commit `.cache/`, `*.exe`, or generated plugin modules.
