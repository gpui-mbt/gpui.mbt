# Production Readiness Gap Register

Assessment verdict for `gpui.mbt` `0.10.11+`: **not production-ready for 1.0 release**.

While the portable MoonBit runtime layers, contract checker, seeded QuickCheck
properties, Xvfb X11 smoke CI, and macOS/Ubuntu/Windows vertical slices are substantial,
[the 1.0 release ledger](release-gates.json) remains `pending` across all 12
required release gates and every row in [the GPUI compatibility matrix](compatibility.md)
remains `planned`.

## 1.0 Release Gate Status (`release-gates.json`)

Every gate below stays `pending` until verifiable CI reports, artifact
manifests, or audited comparisons are recorded without synthetic placeholders:

| Gate | Ledger State | Implemented Foundations | Remaining 1.0 Blockers |
| --- | --- | --- | --- |
| `compatibility` | `pending` | Top-level portable [keymap](../keymap/binding.mbt) (`Keystroke`, `KeyBinding`, `Keymap`, [KeyContext](../keymap/context.mbt), [DispatchTree](../keymap/dispatch_tree.mbt)), O(N) indexed `FlexTreeLayout`, memoized intrinsic measurement, seeded PBT suites | Upstream `zed-industries/zed` behavioral comparison reports across all 19 concept rows; none promoted from `planned` |
| `correctness` | `pending` | Deterministic model tests, fixed-seed QuickCheck suites, security/stability harnesses | Complete `turtles` mutation ratchet & reviewed survivor disposition across all critical portable packages |
| `platform_tier1` | `pending` | Portable [multi-window loop](../app/multi_window.mbt) (`run_windows`), [renderer recovery](../app/recovery.mbt) (`RendererRecovery`, non-blocking `MultiWindowRecoveryRuntime::step(..., timeout_ms=0)`), `Busy` backpressure in [runtime.mbt](../app/runtime.mbt), [ScriptedBackend](../platform/testing/scripted_backend.mbt), headless Xvfb X11 smoke ([run_x11_smoke_xvfb.sh](../scripts/run_x11_smoke_xvfb.sh)), X11 RGBA8 readback verifier ([examples/x11_readback](../examples/x11_readback/main.mbt)), deterministic IME verifier ([run_ime_verifier.sh](../scripts/run_ime_verifier.sh), real physical IME `NOT_RUN`), strict structured integration evidence emitter ([emit_integration_evidence.mbtx](../scripts/emit_integration_evidence.mbtx)), headless macOS bundle smoke | Tier 1 native window E2E (create/use/close, focus, clipboard, live physical-keyboard IME, screen-reader accessibility, HiDPI, native multi-window & GPU recovery) on macOS, Ubuntu, and Windows; X11 has no XIM/TextInput session ingress and X11 scale factor is fixed at 1.0 |
| `text` | `pending` | Strict UTF-8/UTF-16 [TextDocument](../text/document.mbt), bounded [TextField](../controls/text_field/model.mbt), `text_session`/`text_host`/`text_adapter`, multilingual CoreText tests (Japanese, mixed script, combining marks, emoji, bidi/RTL, missing font) in [macos_text_wbtest.mbt](../platform/macos_text/macos_text_wbtest.mbt) | Native physical-keyboard IME qualification across macOS/Ubuntu/Windows, rich-text/multi-line editor contracts, and Linux/Windows shaping parity evidence |
| `performance` | `pending` | Indexed O(N) `core` entity/scheduler queues, indexed O(N) layout/element/scene passes, headless native benchmark binary ([testing/benchmarks](../testing/benchmarks/main.mbt)) and statistical runner ([run_benchmarks.py](../scripts/run_benchmarks.py)) documented in [performance.md](performance.md) | Reviewed, pinned-runner baselines across Tier 1 native hosts + GPU damage-tracking/retained-layer benchmarks and 120fps visual pacing checks |
| `stability` | `pending` | 8-scenario portable stress harness ([stability_test.mbt](../testing/stability/stability_test.mbt)) covering entity churn, window churn, timer/task cancellation, resize storms, input storms, long multilingual docs, 1,000+ node trees, and recovery churn | Long-duration native host & GPU resource soak testing across Tier 1 OS backends |
| `api` | `pending` | [API stability policy](api-stability.md), `.mbti` interface snapshots, portable examples | Complete conceptual migration guide and final 1.0 freeze review of public `.mbti` snapshots |
| `dependencies` | `pending` | Automated runtime edge enforcement in [check_contracts.py](../scripts/check_contracts.py) and [lint_invariants.mbtx](../scripts/lint_invariants.mbtx) (MoonBit `core` only; QuickCheck/harnesses test-only) | Final 1.0 audit manifest signed for release tag |
| `supply_chain` | `pending` | [Upstream provenance rules](provenance.md), pinned CI toolchain workflows | Reproducible release archive checksums, license/notice bundle audit, and signed release artifacts |
| `diagnostics` | `pending` | Structured `FrameworkError` subsystem/context codes across portable layers and crash-resistant bounded checks | Verified native crash/panic dump retention and visual failure artifact triage across Tier 1 CI runners |
| `security_boundaries` | `pending` | Explicit trust boundary specification ([security-boundaries.md](security-boundaries.md)) and executable boundary test suite ([security_test.mbt](../testing/security_boundaries/security_test.mbt)) | Native C/Objective-C/Win32 FFI fuzzing & external host security audit |
| `clean_consumer` | `pending` | Multi-target portable clean-consumer harness ([test_clean_consumer.py](../scripts/test_clean_consumer.py), supporting `--mode workspace`, `--mode mooncakes`, and `--mode both`) and macOS bundle consumer harness ([test_macos_app_consumer.py](../scripts/test_macos_app_consumer.py)) | Automated CI verification against immutable tagged Mooncakes releases across all Tier 1 hosts |

## Foundations Implemented in This Gap-Closure Pass

- **O(N) scaling in hot paths (Wave A)**:
  - [core/app.mbt](../core/app.mbt), [core/entity.mbt](../core/entity.mbt), and [core/scheduler.mbt](../core/scheduler.mbt): indexed entity table with thresholded compaction, head-pointer work queue, and single-pass `O(T log T)` timer promotion.
  - [layout/tree.mbt](../layout/tree.mbt) and [layout/tree_intrinsic.mbt](../layout/tree_intrinsic.mbt): `FlexTreeIndex` child lookup, `O(N)` preorder validation, and memoized intrinsic measurement.
  - [element/element.mbt](../element/element.mbt), [element/deferred.mbt](../element/deferred.mbt), [element/pointer_outside.mbt](../element/pointer_outside.mbt), [scene/snapshot.mbt](../scene/snapshot.mbt), and [scene/image.mbt](../scene/image.mbt): indexed `Map` lookups and `StringBuilder` JSON serialization.
- **Portable multi-window, backpressure, and recovery runtime**:
  - [app/multi_window.mbt](../app/multi_window.mbt) (`run_windows`, `MultiWindowOutcome`), [app/recovery.mbt](../app/recovery.mbt) (`RendererRecovery`, `MultiWindowRecoveryRuntime::step(..., timeout_ms=0)`), and [app/runtime.mbt](../app/runtime.mbt) (`Busy` backpressure) backed by per-window state in [platform/testing/scripted_backend.mbt](../platform/testing/scripted_backend.mbt).
- **Portable keyboard & action resolution**:
  - Top-level [keymap/binding.mbt](../keymap/binding.mbt), [keymap/context.mbt](../keymap/context.mbt), and [keymap/dispatch_tree.mbt](../keymap/dispatch_tree.mbt) (`Keystroke`, `KeyBinding`, `Keymap`, `KeyContext`, `DispatchTree`).
- **Verification harnesses & consumer verification (Waves B–C)**:
  - [testing/benchmarks/main.mbt](../testing/benchmarks/main.mbt) + [scripts/run_benchmarks.py](../scripts/run_benchmarks.py)
  - [testing/security_boundaries/security_test.mbt](../testing/security_boundaries/security_test.mbt)
  - [testing/stability/stability_test.mbt](../testing/stability/stability_test.mbt)
  - [platform/macos_text/macos_text_wbtest.mbt](../platform/macos_text/macos_text_wbtest.mbt) (CoreText multilingual regressions)
  - [scripts/test_clean_consumer.py](../scripts/test_clean_consumer.py) (`workspace` / `mooncakes` / `both` modes)

See [release.md](release.md) and [release-gates.json](release-gates.json) for gate transition rules and evidence requirements.
