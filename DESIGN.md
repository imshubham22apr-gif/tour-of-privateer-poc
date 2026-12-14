# Tour of Privateer POC — Design Note

## Intended Learner
- **Path A learner**: A newcomer or platform/security engineer evaluating Privateer who wants to install and run a plugin locally with the `pvtr` CLI without needing a `grc.store` account, token, or live cloud environment.
- **Path B learner**: A new plugin author who wants to generate a plugin from a Gemara Control Catalog, understand the generated `privateer-sdk` structure, implement and unit-test a deterministic assessment step, and run it locally via `pvtr`.

## Learning Paths & Connection
The tour consists of two sequential paths sharing a single, deterministic local fixture (`local-demo` / `sample-catalog.yaml` / `sample-config.yml`):
1. **Path A (`path-a-cli.html`) — Run a plugin with the `pvtr` CLI**:
   - Bootstrap/build the pinned `pvtr` binary into `.cache/` (no sibling checkout or prebuilt binary required).
   - Build and locally install the deterministic tutorial plugin (`pvtr install --local`) so Path A does not depend on `grc.store`.
   - List installed plugins (`pvtr list --installed`), run against `sample-config.yml` (`pvtr run`), inspect the generated JSON/YAML/SARIF result file under the configured write directory, and understand exit codes (`0` = Passed, `1` = Failed / Needs Review / Unknown, `3` = plugin/loader/panic error, `4` = config/missing plugin error).
2. **Path B (`path-b-sdk.html`) — Build a plugin with `privateer-sdk`**:
   - Start from `sample-catalog.yaml` (Gemara `ControlCatalog`).
   - Run `pvtr generate-plugin` using the pinned local `plugin-generator-templates` checkout (`--local-templates`).
   - Inspect where data collection (`data/`), reusable steps (`evaluation_plans/reusable_steps/`), evaluation plan (`evaluation_plans/`), and plugin metadata (`main.go` / `cmd/`) live.
   - Replace the placeholder step with a deterministic assessment step that reads `sample-config.yml` (`outcome: pass|fail|review|unknown`), write and run `go test -count=1 ./...`, build, install locally, and run both passing and failing/review cases.

## Local / No-Token Model
- Zero `grc.store` credentials, GitHub tokens, or host-machine mutations.
- Network is used only during bootstrap to clone the three pinned public repositories (if not already cached in `.cache/`) and to download Go module dependencies.
- All generated sources, binaries, and run outputs stay under `.cache/` (gitignored).

## Pinned Refs
- `privateerproj/pvtr`: `8c9a1ffb0da30ee5715700f370bcb845bc0463b8` (Go `1.27.4`, `privateer-sdk v1.36.0`, `go-gemara v0.13.0`)
- `privateerproj/privateer-sdk`: `f497995fc7b59cc7f8c305da1e3794f9c2105c8d`
- `privateerproj/plugin-generator-templates`: `2a07f2b244bee827223ab5b9024f27e614790e25`

## Expected Output Files
- `.cache/bin/pvtr.exe` (or `pvtr` on POSIX)
- `.cache/generated-plugin/` (generated plugin source + binary)
- `.cache/output/<target>/<target>.json` (or `.yaml` / `.sarif`)

## Verification Plan
`verify-tour.ps1` will report three separate stages and propagate failures honestly:
1. **POC content checks**: HTML structure (`<h1>`, heading order), local file links, fragment anchors (`#...`), `pinned-sources.json` and sample YAML/JSON syntax, plus a negative test against broken fixtures.
2. **Tour demo**: Bootstrap pinned repos into `.cache/`, build `pvtr`, generate/build/test the sample plugin, install locally, run passing and failing configs, and validate result files and exit codes. (Requires `go` on `PATH`.)
3. **Optional upstream `pvtr` checks** (`-RunUpstreamE2E` / `-RunUpstreamUnit`): Run `TestLocalPlugin` with `PVTR_E2E_TEMPLATES` pointing to `.cache/plugin-generator-templates` and report any platform-specific failures (e.g. `TestDoctorCheckWriteDirectory/exists` on Windows) separately without hiding them.

## Exclusions
- No `grc.store` login, plugin publishing, or release signing.
- No host-scanning or production cloud API calls.
- No fabricated newcomer usability study results.
