# Platform boundary contract

Portable packages (`primitives/`, `core/`, `layout/`, `scene/`, `element/`, `app/`, `capability/`, `mcp/`) must remain free of OS handles and FFI (`scripts/lint_invariants.mbtx`). Native backends live in `platform/*`, `ubuntu/`, `x11/`, `headless_egl/`, and `windows/`.

## Runtime backpressure, multi-window, and recovery contract

Portable event loops in `app/` (`run_window`, `run_windows`, `run_window_with_recovery`, `run_windows_with_recovery`, and `MultiWindowRecoveryRuntime`) treat `PlatformError::Busy` as non-fatal presentation backpressure rather than a fatal abort:

- When `Backend::present` returns `Err(Busy)`, the window keeps its dirty state pending instead of tearing down the loop, and `Busy` never increments renderer-recovery failure counts.
- If the backend declares `Capability::FrameScheduling`, the window waits for `PlatformEvent::FrameCompleted(id)` before re-presenting.
- If the backend does not declare `Capability::FrameScheduling`, the window yields to `Backend::next_event` and clears the wait flag on the next event or timeout instead of spinning.
- `app::run_windows` keeps its strict fail-fast error contract on non-`Busy` present failures while isolating per-window dirty state, `Busy` backpressure, monotonic sequences, and close/destroy lifecycles.
- `app::run_windows_with_recovery` and `app::MultiWindowRecoveryRuntime` provide opt-in multi-window recovery sharing `RendererRecovery`:
  - `RecoveryScope::Surface(window_id)` isolates `SurfaceLost` to the affected window so sibling windows continue receiving input and presenting frames.
  - `RecoveryScope::SharedDevice(live_window_ids)` coordinates `DeviceLost` across all live (non-closing, non-destroyed) windows on the shared backend, invoking device recreation and GPU image/texture re-upload once per attempt under the bounded backoff/deadline policy.
  - Closing or destroyed windows are never revived during automatic or explicit recovery (`restart_surface_recovery` / `restart_device_recovery`).
- **Non-blocking host event-loop integration (e.g. `emoon`)**: construct `MultiWindowRecoveryRuntime::new(backend, windows)` and pump one bounded step per host tick via `runtime.step(backend, recover_fn, now_ms_fn, on_renderer_state=..., timeout_ms=0)`, interleaving host I/O between `PumpStep::Running` ticks until `PumpStep::Completed(outcome)`:

```moonbit
let runtime = @app.MultiWindowRecoveryRuntime::new(backend, windows)
// Inside the host's external tick (e.g. emoon / libuv poll loop):
match runtime.step(
  backend,
  recover_fn,
  now_ms_fn,
  on_renderer_state=on_state,
  timeout_ms=0,
) {
  @app.PumpStep::Running => () // yield back to host I/O
  @app.PumpStep::Completed(outcome) => handle_exit(outcome)
}
```

- **Downstream provenance (`f4ah6o/gpui@0.10.11` vs. local candidate SHA)**: published `f4ah6o/gpui@0.10.11` includes the merged PR `#318` runtime additions (`MultiWindowRecoveryRuntime`, `PumpStep`, `RecoveryScope`, `run_windows_with_recovery`, `Busy` backpressure handling, X11 Xvfb smoke workflow, and strict artifact-backed evidence). Downstream consumers such as `emoon` must record both the `moon.mod` version and the exact tested source commit SHA separately for published vs. local-candidate runs and never transfer an old SHA's pass to a new SHA.
- **External host IME backend availability (`emoon`)**: `x11/` (`x11-egl`) supports direct UTF-8 keyboard text (`set_direct_keyboard_text`) but does **not** implement an XIM/TextInput IME session (`x11_ime_session=unsupported`); `headless_egl/` is displayless offscreen rendering with no OS IME ingress. External hosts requiring OS IME sessions on Linux must target `ubuntu/` (`@ubuntu.TextHostRoute`, implementing `@text_host.TextInputHost` over Wayland `zwp_text_input_manager_v1` on a live compositor), or `platform/macos/` (`NSTextInputClient` / `platform/macos_app` on Apple Silicon macOS via `./script/test_macos.sh`). Portable packages (`primitives/`, `core/`, `layout/`, `scene/`, `element/`, `text*`, `app/`) remain strictly free of OS dependencies.

## Linux vs macOS native host capability matrix

| Capability | `x11/` (Linux X11 + EGL/GLES2) | `headless_egl/` (Linux displayless EGL/GLES2) | `ubuntu/` (Linux GTK4/GL) | `platform/macos/` (macOS Metal + CoreText) |
| --- | --- | --- | --- | --- |
| `create_window` signature | `(width: Int32, height: Int32, title: String, visible~ : Bool = true)` | `(width: Int32, height: Int32, title: String, visible~ : Bool = true)` | `(width: Int32, height: Int32, title: String)` | `(title: String, width: Double, height: Double)` |
| Multi-window (`WindowId`) | Supported | Supported | Supported | Supported |
| Visibility & unfocused show | `visible~` + `Host::set_visible(win, bool)` | `visible~` + `Host::set_visible(win, bool)` (offscreen state) | Always visible on create (no `set_visible`) | `Host::start_background()` + `Host::show_window_unfocused(win)` (older dylib returns typed error) |
| Window control | `set_title`, `set_size(Int32, Int32)`, `wake`, `request_close`, `destroy_window` | `set_title`, `set_size(Int32, Int32)`, `wake`, `request_close`, `destroy_window` | `set_title`, `set_size(Int32, Int32)`, `wake`, `request_close`, `destroy_window` | `set_title`, `set_size(Double, Double)`, `wake`, `request_close`, `destroy_window` |
| `present_and_capture` (RGBA8 readback) | Supported | Supported | Supported | Supported (feature level 6, drawable required) |
| `StyledTextRun` measurement/render | Pango/Cairo (`platform/linux_text`) | Pango/Cairo (`platform/linux_text`) | Pango/Cairo (`platform/linux_text`) | CoreText (`platform/macos_text`) |
| `Busy` / `FrameCompleted` backpressure | Handled in `app/` | Handled in `app/` | Handled in `app/` | Handled in `app/` |
| Scene transport | Private flat records | Private flat records | Private flat records | Canonical schema-1 JSON (levels 4–6) |

## Cross-repository integration evidence (`integration-evidence.json`)

To coordinate verification across `gpui.mbt`, `node.mbt`, `nodecute`, and `emoon`, `scripts/emit_integration_evidence.mbtx` emits and JSON-validates a `schemaVersion: 1` report interoperable with `emoon`'s `scripts/integration_evidence.mjs` (`validateIntegrationEvidence`):

- Required metadata: 40-char lowercase hex `sourceSha` (read from `.git/HEAD` unless overridden), explicit `measured` boolean, `dirty` boolean (requiring a 64-char SHA-256 `diffDigest` when `true`), `os` (`linux` / `darwin`), `arch` (`x64` / `arm64`, normalizing `amd64` → `x64`), `toolchain` JSON object (`--toolchain-kv key=value`), non-empty `profile`, and real artifact byte sizes and SHA-256 digests (`--artifact <path>`).
- Required check IDs for `gpui.mbt`:
  - `gpui.window.lifecycle`: multi-window, visibility, close lifecycle, `Busy` backpressure, and recovery checks.
  - `gpui.scene.readback`: `present_and_capture` RGBA8 readback and scene feature level verification.
  - `gpui.text.ime`: monotonic host sequence ordering, `StaleWindow` / `StaleEpoch` rejection, and styled text measurement.
- Strict artifact-backed verification: `scripts/emit_integration_evidence.mbtx` separates output formatting from `verify_measured_check`. When `--measured` is set, every `PASS` check must reference at least one real, non-empty, hashed artifact inside `--artifact-root` (path traversal such as `../` is rejected) whose contents contain a check-specific structured proof line — exact marker at line start with required measured fields, not a substring anywhere in prose:
  - `gpui.window.lifecycle`: `X11_SMOKE_VERIFIER_PASS ... exit_code=0 leftover=0 sha=<sourceSha>` (or `MACOS_LIFECYCLE_PASS`).
  - `gpui.scene.readback`: `READBACK_PASS ... initial=220x140 updated=220x140 resized=280x180 negative=6 exit_code=0 leftover=0 sha=<sourceSha>` from the real Xvfb/Mesa `present_and_capture` verifier, including its six rejected negative buffers.
  - `gpui.text.ime`: `IME_VERIFIER_PASS sha=<sourceSha> ... packages=6 ... adapter=PASS ubuntu_protocol=PASS x11_direct_input=PASS os_real_ime=NOT_RUN x11_ime_session=unsupported scope=...x11-no-ime-session... real_physical_ime=NOT_RUN` (retained for `schemaVersion=1` compatibility with consumers parsing `detail` for `real_physical_ime=NOT_RUN`).
  - Additive machine-readable IME scope checks (all `schemaVersion=1` compatible, mirrored in `metrics`):
    - `gpui.text.ime.adapter`: deterministic Japanese preedit, candidate rect, commit, cancel, re-edit, selection, focus loss, `StaleWindow` / `StaleEpoch` isolation (`adapter=PASS`).
    - `gpui.text.ime.protocol`: Ubuntu Wayland `zwp_text_input_manager_v1` decoder/transport (`ubuntu_protocol=PASS`).
    - `gpui.text.ime.direct_input`: X11 direct keyboard UTF-8 text commit wire (`x11_direct_input=PASS`, distinct from OS IME).
    - `gpui.text.ime.os_real`: OS / physical-keyboard IME session (`NOT_RUN` on X11/Xvfb; `PASS` requires a dedicated SHA-bound `OS_IME_VERIFIER_PASS ... os_ime=PASS` proof and rejects deterministic `IME_VERIFIER_PASS`).
  Synthetic self-tests, 0-byte files, failure text quoting a marker, modified measurements, swapped logs, and proofs from another source SHA are rejected, and checks without dedicated verification remain `NOT_RUN`.

## macOS Metal scene extensions

`platform/macos.Host` accepts the scene feature levels below. These levels are
not a new public binary scene format: macOS transports the canonical schema-1
JSON, while Linux backends retain their own private flat records. The original
macOS dylib v1 function table and legacy preview path are unchanged. An older
dylib still handles legacy scenes; the optional extension symbols report
`unsupported_capability` when unavailable.

| Feature level | macOS native rendering |
| --- | --- |
| 4 | Solid rounded quads and borders rendered with an antialiased signed-distance function; rectangle clip chains and affine transforms apply. |
| 5 | Ordered image items with a host-owned frame uploaded as straight-alpha RGBA8. Images honor the item/image bounds, clip chains, transforms and opacity. |
| 6 | Bounded single-line `StyledTextRun` via CoreText (family, weight, size and origin), and opt-in readback of the presented Metal drawable. |

Upload image pixels with `Host::upload_image` before presenting the referenced
resource ID and frame index; the uploaded dimensions must match the resource
metadata. Host storage is limited to 64 MiB and 1,024 frames. Upload makes a
copy; `Host::release_image` releases an ID's frames and explicit renderer
recovery rebuilds GPU textures from the retained bytes. No file decoding or
remote resource loading is done by the backend.

`Host::present_and_capture` returns `(pixel_width, pixel_height, rgba)` where
RGBA8 rows run top-to-bottom. It captures the actual drawable contents, not
window chrome, no screen-capture permission or test hooks needed. It waits for
Metal completion and allocates a bounded buffer; use `Host::present` for normal
rendering. A visible/discoverable native drawable and Metal device are still
required.

Unsupported capabilities include gradients, arbitrary polygons, encoded image
decoding, multiline/bidi styled text, and color glyph rasterization. Font face
and weight matching use the installed macOS fonts with CoreText fallback;
results need not be pixel-identical to another backend. Existing unstyled text
keeps its original bounds and size limits. To run the background-window pixel
check against a production dylib on macOS: build with
`./script/build_and_run.sh --build`, then run
`_build/macos/GpuiNative.app/Contents/MacOS/GpuiNative --enhanced-scene`.
`./script/test_macos.sh` also includes this check.
