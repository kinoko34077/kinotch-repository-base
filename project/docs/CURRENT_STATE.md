# Current State

Base version: `0.5.28` (source candidate; release/Canary acceptance pending)

Behavioral baseline: v0.5.24 remains the accepted release. v0.5.27 is a source candidate adding explicit reference-mode Default paths and diagnostics; normal legacy behavior and existing consumer adoption are not changed. The v0.5.23 bounded maintenance-patch source snapshot hashing remains explicitly ordinal/culture-independent, preserving identical provenance across Linux and Windows cultures. It retains the v0.5.22 Windows path/platform hardening and the accepted maintenance-patch provenance chain.

## Implemented

- Windows PowerShell 5.1の構造化native `.exe`引数を直接伝達する修正候補（#89）。埋込引用符・空引数・空白・末尾backslash・非0終了を現在の実行エンジンで回帰確認。既存release/固定参照pinは別受入まで不変。

- Base / Project physical boundary
- Base自身のREADME、Project Manifest、SPEC、CURRENT_STATE
- Common AGENTS and fixed read order
- knt command router with doctor, verify, base-check, and base-refresh
- Project Manifest / Action Registry / Surface Registry runtime schema validation
- Error / Result / Progress / Resource / Artifact schema definitions
- Profile existence and Profile / Surface contradiction diagnostics
- Manifest path and command cwd diagnostics
- Strict Base hash index and deterministic refresh
- Base-issued bounded maintenance patch adoption preserves a legacy consumer's source `BASE_VERSION`, binds exact source snapshot + ordered patch provenance + source/target hashes, rejects arbitrary/unregistered patch IDs and drift, and leaves full-snapshot adoption semantics unchanged
- Base self-test runner with filesystem-boundary and Default-lifecycle regression coverage
- Base index refresh fails closed when the required path-containment helper is absent
- Base-owned Project docs templates are regression-checked against links to unmaterialized README targets
- Base and Runtime Meta under .kinotch/meta/
- New Repository templates under .kinotch/templates/project/
- Runtime Contractの確定済み / Runtime Phase 1候補の区別
- .ai-guidelinesとの責任分離
- PowerShell 7 / Windows PowerShell fallback for Base verification commands
- Cross-platform repository-relative Base path normalization
- Exact-one `oneOf` and schema-valued `additionalProperties` validation
- Base Schema keyword subset audit
- Machine-readable Surface / Tool Default Catalog and Catalog schema validation
- `knt init` support for all eight Surface Profiles and repeated Tool Defaults
- Surface Profile selection no longer injects Runtime modules; new templates start with an empty module list
- `knt migrate` catalog-driven dry-run / explicit apply with `OVERRIDE` and `DISABLED` preservation
- Phase 4 Canary shape validation with existing-equivalent `OVERRIDE` detection
- Phase 4A read-only verification completed; Phase 4B/4C adoption record now
  contains nine clean Base v0.3.8 adopters: `jev-audit`, `kinotch-api`,
  `lyric_reader_page`, `weather-widget`, `memory-game`,
  `Structured-Cell-Automaton`, `2bit-cell-automaton`, `colony-ai`, and
  `refil-viewer`
- `refil-viewer` retains its Project-owned Vue/Vite viewer as `web-app=OVERRIDE`;
  the former duplicate-`pageIndex` build blocker is repaired and current
  repository verification is GREEN
- Default implementation templates for `ci-test`, `pwa`, `generated-integrity`, and `file-io`
- Surface Default helpers for `cli`, `windows`, `mcp`, and `api`
- CLI Surface Kit common option parsing, stdout/stderr helpers, generic result rendering, and exit handling; Project-specific arguments remain untouched
- Windows Surface Kit path/drop normalization, lazy native file/folder/save pickers,
  progress state, cooperative cancel flag, Explorer/clipboard, and error-dialog boundary
- MCP Surface Kit boundary descriptor for input validation, working-directory and
  resource-path resolution, diagnostics, generic error conversion, and host-owned dispatch
- API Surface Kit plain-object request/correlation context, health response,
  permissive error envelope, and replaceable validation/auth/rate/logging hook boundary
- `knt verify` integration for selected PWA and generated-integrity checks
- Manifest-less read-only `knt migrate` repository-shape probe using package, Cargo,
  Python, workflow, and web-asset markers
- Shape Probe filters Tool candidates through detected Surface compatibility before
  presenting a Default candidate
- Shape-probe self-test fixtures reconstruct an explicit workflow set per case so unrelated repository workflows cannot affect CI-shape classification
- Explicit `knt migrate --apply` materialization of missing safe Default helpers
- `knt verify` remains an L1 Hard Base command; it is not a Tool Default and is not disabled by Default state
- `ci-test` workflow generation with doctor → setup → verify, separate from the Base repository workflow
- Generated-integrity source and artifact SHA-256 stale checks
- Relative-base-path-safe PWA defaults and explicit UTF-8 text-only file-io helper scope
- Existing-surface compatibility validation for explicit `knt migrate --default` selections
- Windows PowerShell 5.1-compatible Windows helper host detection
- Strict Surface/Tool compatibility validation in init, migrate, and doctor
- External `-BaseOverride` restricted to read-only shape probing; writes require a repository-local `.kinotch/`
- Structured `exec` / `args` Project commands with safe forwarded-argument handling; legacy commands reject forwarded arguments
- Project command output is captured separately from its native exit code so `knt verify` propagates failing fallback commands
- Project-root containment checks for generated-integrity and file-io helpers
- Default Catalog semantic validation, Surface `OVERRIDE` detection, verification-aware CI detection, and conflict-to-`OVERRIDE` materialization
- Atomic Default materialization with MISSING / IDENTICAL / CONFLICT preflight planning
- OS-aware Project-root path containment: case-insensitive on Windows and case-sensitive on Unix-like systems
- Explicit migrate Surface/Manifest consistency checks and doctor rejection of disabled `DEFAULT` Surfaces
- Common CI runs Project setup before verification, and shape probing does not classify Wrangler-only Web projects as API
- Common Python build metadata such as `*.egg-info/` is ignored by the Base root hygiene rules
- Common Cloudflare build outputs such as `.wrangler/` and `artifacts/` are ignored by the Base root hygiene rules
- Common Python audit/cache and browser test-report outputs are ignored by the Base root hygiene rules
- Default provenance records the Base version and final materialized-file SHA-256 values; doctor protects unchanged DEFAULT implementations from silent edits
- Default materialization and generated helper writes reject symlink, junction, and reparse-point traversal below trusted roots
- Materialization plans compare current templates with recorded provenance, safely remove unchanged stale files, and preserve modified stale files as `OVERRIDE`
- `DISABLED` Defaults reconcile tracked unchanged files through dry-run/apply without deleting modified Project files
- Base refresh rejects protected content changes without a `BASE_VERSION` bump and does not rewrite the existing index on rejection
- Base-check, Default materialization, generated helpers, and lifecycle cleanup reject symlink, junction, and reparse-point traversal below trusted roots
- Default cleanup trusts only current template paths and catalog-declared `retired_paths`; unrelated recorded provenance is preserved
- Project `ci-test` finalization selects one runner from the Manifest (`gui_windows` → Windows PowerShell; otherwise Ubuntu PowerShell); the Base workflow retains its three-environment matrix
- Default implementation checks are derived from `.kinotch/templates/defaults/<id>/` instead of a second hardcoded doctor inventory
- PWA init, migrate, and Default upgrade share one finalization path
- CLI `--` option termination preserves Project arguments; API error details accept any JSON value and named hooks remain backward-compatible
- MCP executable helper, Agent Surface Kit, Config Default, and Logging Default are materialized without adding a dispatcher, planner, secret policy, or Runtime dependency
- The common CI workflow and generated `ci-test` workflow verify on Ubuntu PowerShell, Windows PowerShell Core, and Windows PowerShell 5.1
- A dedicated private `kinoko34077/kinotch-default-canary` repository was
  created with `knt init` using `cli`, `ci-test`, `config`, and `logging` as
  `DEFAULT` packs. Its generated provenance, local `doctor`, `base-check`, and
  `verify` gates pass, and its initial Base Verify plus generated Default Verify
  workflows passed. It is not an existing-repository migration.

## In progress

- KiNoTch. Runtime v0.1 reference implementation now exists in the separate
  `kinotch-runtime` repository.
- Runtime v0.1 Execution Contract canonicalization is complete in Runtime.
- The first `jev-audit` CLI/MCP Pilot evaluation is complete, with a maturity
  matrix and accepted ADR in Runtime.
- The `kinotch-api` JavaScript design probe is complete: Action ID and error
  semantics are PARTIAL GO through a test-only probe; production Runtime
  integration remains HOLD.
- Runtime Portable Contract semantics are owned by `kinotch-runtime`; Base
  does not duplicate the portable definitions.
- The SynTrail-LM design-only third Pilot evaluation is complete in Runtime:
  Progress is PARTIAL GO, direct CancellationToken mapping is REVISE/REJECTED,
  and Resource / Artifact are HOLD. No SynTrail-LM production code or Rust
  Runtime crate was added.
- The fourth `standby-display` and fifth `dev_agent` design probes are also
  complete in Runtime. Generated artifact/hash integrity remains Project
  tooling; AgentBackend remains Agent-owned. Only a narrow artifact-reference
  meaning is a provisional PARTIAL GO candidate. No Surface Pack or production
  integration was added.
- Default-first standardization completed the safe Phase 3B implementation
  slice, Phase 4A read-only validation, Phase 4B adoption-safety hardening,
  and the Phase 4C adoption review. Nine repositories are now recorded as
  cleanly adopted at Base v0.3.8: `jev-audit`, `kinotch-api`, `lyric_reader_page`,
  `weather-widget`, `memory-game`, `Structured-Cell-Automaton`,
  `2bit-cell-automaton`, `colony-ai`, and `refil-viewer`; existing
  CLI/MCP/API/generated/browser/PWA/Streamlit/viewer behavior remains
  Project-owned as `OVERRIDE`.
- Base v0.5.24 remains the accepted maintenance release baseline; v0.5.27 is the #66 reference-mode source candidate, not a release.
- `project/docs/BASE_RELEASE_CHECKLIST.md` is the accepted Base release evidence checklist added by PR #35; it requires Base doctor/base-check/verify/self-tests plus same-version validation in `kinotch-default-canary` and explicitly does not authorize consumer adoption or bulk synchronization.
- Surface Default Kit expansion is complete for the v0.5.0 safe slice: CLI, Windows,
  MCP, API, Agent, Config, and Logging helpers are implemented and ready for normal
  Phase 5 maintenance.
- `refil-viewer` is `ADOPTED` at Base v0.3.8. Its repository-local Base
  state remains intact, its Project-owned Vue/Vite viewer remains `OVERRIDE`,
  the former duplicate-`pageIndex` defect is repaired, and current hosted
  Verify `36867212304` succeeds through Base/project diagnostics and Project
  verification. No newer Base sync is implied.
- `standby-display` remains `STAGED`: its PWA and generated-asset boundaries
  are existing `OVERRIDE` implementations, but its root hygiene files differ
  from Base and require an explicit merge decision before adoption.
- `SynTrail-LM` remains `STAGED` for a future clean-tree decision; its
  user-owned dirty files were not modified. `dev_agent` and `IDS-Composit` are
  `NOT_ADOPTED` pending explicit repository-local Base decisions, and
  `srt2subtitle` remains `N/A` because only its GitHub tree was inspected.
- Phase 4C is complete as an adoption decision phase, not as a requirement to
  install Base into every repository. The current position is Phase 5,
  gradual repository adoption and maintenance.
- The canonical four-layer policy is `.kinotch/meta/06_DEFAULT_FIRST_STANDARD.md`.
- The Default Catalog is `.kinotch/defaults/catalog.json`; it is the single
  source for supported Surface / Tool Default identifiers and aliases.
- The Phase 4A read-only classification, Phase 4B adoption record, and Phase
  4C operation state are kept in `project/docs/DEFAULT_ROLLOUT_DRY_RUN.md`.
  That table records adoption state, not Default maturity. No bulk migration
  is planned.
- Phase 5 now includes a local `knt init` adoption canary so Default behavior
  is exercised before any additional existing repository is changed.
- `knt init` now generates a safe multi-profile Project Overlay, and `knt migrate`
  reports Default Pack candidates by default and applies them only with explicit
  `--apply`, preserving existing `OVERRIDE` / `DISABLED` states.

## Known issues

- Runtime v0.1 exists as a small, provisional Python reference implementation.
- The first `jev-audit` Pilot is complete, but one Python repo is not enough to
  declare a stable cross-repository Contract.
- Runtime module declarations are explicit Project data; selecting a Surface
  Profile does not imply or inject Runtime packages.
- The dependency-free validator implements the JSON Schema keywords used by this Base, not every future JSON Schema keyword.
- Execution schemas under `.kinotch/schemas/` are Base validation compatibility
  copies. The Runtime canonical source is maintained in the separate Runtime
  repository and is not independently edited here.
- The Base smoke command is intentionally unconfigured because Base itself has no production entry point.
- The generated file-io helper is intentionally UTF-8 text-only; binary format
  handling remains Project-owned through the callback boundary.
- Base and generated Default helpers reject link traversal below trusted roots;
  Projects that require symlink/junction-based layouts remain responsible for
  their own `OVERRIDE` implementation.

## Current constraints

- Runtime packages are not required for Base use.
- Production deploy policy remains project-specific.
- Base-wide Meta belongs under .kinotch/meta/.
- New repositories use .kinotch/templates/project/ as their generation source.
- Base v0.5.24 remains the accepted Phase 5 release baseline; reference-mode source development does not change Runtime ownership, and Runtime semantics remain
  unchanged and existing repositories are not bulk-migrated. Runtime and Default Canary embedded Base versions are tracked by their own repositories rather than inferred from the Base baseline.

## 参照型Baseの開発（#66）

B0–B1.3 (#67–#70)、B2 source候補 (#71)、固定origin/隔離Git/統合Router/非破壊移行判定 (#72)、独立stageでの移行候補・検証・復元 (#73)、固定供給・host入口・新規Project seed (#76/#77) はmainへsource限定受入済み。既存利用者の配布方式・正式Base v0.5.24は未変更。信頼済み承認源・host保護・本番入口/実consumer採用は未受入であり、本番利用可能とは扱わない。設計・検証範囲はADR0006、#66を参照。

## Next work

1. Keep using the private `kinoko34077/kinotch-default-canary` repository as
   the evidence point for the selected CLI, CI, Config, and Logging Defaults;
   do not treat it as an existing-repository migration.
2. Return to normal Phase 5 maintenance; do not run a periodic full-repository
   audit or bulk synchronization.
3. Preserve existing `OVERRIDE` / `DISABLED` implementations and do not
   bulk-rewrite existing repositories.
4. Keep Default behavior removable and Project-owned; do not add Domain
   behavior or a universal Surface library.
5. Keep Runtime provisional until additional heterogeneous repositories
   validate the same Portable meanings.
6. Do not add Runtime modules or Domain adapters to Base merely because a
   Surface Kit helper exists.
7. Treat `standby-display` and `SynTrail-LM` as STAGED, keep
   `refil-viewer` ADOPTED at its existing Base v0.3.8 boundary, and keep
   `dev_agent` / `IDS-Composit` as NOT_ADOPTED until active work creates a
   concrete adoption reason.

## Verification

- Base hash check: knt base-check
- Repository diagnostics: knt doctor
- Project gate: knt verify
- Smoke entry: knt smoke
- Base self-tests: .kinotch/tests/run-tests.ps1
- Hosted Base v0.5.13 acceptance gate: Verify #292 (`36322175070`) passed on Ubuntu PowerShell Core, Windows PowerShell Core, and Windows PowerShell 5.1. The Base self-tests passed 111/111 and command-runner regressions passed 8/8 in all three jobs, including reparse traversal protection, stale native exit handling, and compound native exit propagation.

共通host入口のSeed parameter set (#84) は既存承認sessionを再利用するsource受入済み実装。機械用seed CLIの接続はsource候補。正式Verify・保護host・devflow Bootstrapのproduction providerは未受入。
