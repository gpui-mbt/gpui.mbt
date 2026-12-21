# Platform boundary contract

Portable packages (`primitives/`, `core/`, `layout/`, `scene/`, `element/`, `app/`, `capability/`, `mcp/`) must remain free of OS handles and FFI (`scripts/lint_invariants.mbtx`). Native backends live in `platform/*`, `ubuntu/`, `x11/`, `headless_egl/`, and `windows/`.

## Runtime backpressure, multi-window, and recovery contract

Portable event loops in `app/` (`run_window`, `run_windows`, `run_window_with_recovery`) treat `PlatformError::Busy` as non-fatal presentation backpressure rather than a fatal abort:

- When `Backend::present` returns `Err(Busy)`, the window keeps its dirty state pending instead of tearing down the loop.
- If the backend declares `Capability::FrameScheduling`, the window waits for `PlatformEvent::FrameCompleted(id)` before re-presenting.
- If the backend does not declare `Capability::FrameScheduling`, the window retries on subsequent non-empty event batches or `WaitOutcome::TimedOut` ticks instead of deadlocking.
- `app::run_window_with_recovery` separates `Busy` from `SurfaceLost` / `DeviceLost`: `Busy` never triggers surface recovery, and a closing window (`Closing` / `CloseRequested`) is never revived even if `SurfaceLost` or `DeviceLost` arrives during shutdown.
- `app::run_windows` manages multiple independent windows (`WindowId`) on a shared `Backend` and `App`, isolating per-window dirty state, `Busy` backpressure, and close lifecycle so closing one window does not terminate other open windows.

## Linux vs macOS native host capability matrix

| Capability | `x11/` (Linux X11 + EGL/GLES2) | `headless_egl/` (Linux displayless EGL/GLES2) | `ubuntu/` (Linux GTK4/GL) | `platform/macos/` (macOS Metal + CoreText) |
| --- | --- | --- | --- | --- |
| Multi-window (`WindowId`) | Supported | Supported | Single/multi per host | Supported |
| Visibility (`show`/`hide`/`set_title`) | Supported | Supported (offscreen state) | Supported | Supported |
| `present_and_capture` (RGBA8 readback) | Supported | Supported | Backend-specific | Supported (feature level 6, drawable required) |
| `StyledTextRun` measurement/render | Pango/Cairo (`platform/linux_text`) | Pango/Cairo (`platform/linux_text`) | Pango/Cairo (`platform/linux_text`) | CoreText (`platform/macos_text`) |
| `Busy` / `FrameCompleted` backpressure | Handled in `app/` | Handled in `app/` | Handled in `app/` | Handled in `app/` |
| Scene transport | Private flat records | Private flat records | Private flat records | Canonical schema-1 JSON (levels 4–6) |

## Cross-repository integration evidence (`integration-evidence.json`)

To coordinate verification across `gpui.mbt`, `node.mbt`, and `emoon`, `scripts/emit_integration_evidence.mbtx` emits a machine-readable `schemaVersion: 1` JSON report covering:

- `gpui.window.lifecycle`: multi-window, visibility, close lifecycle, `Busy` backpressure, and recovery checks.
- `gpui.scene.readback`: `present_and_capture` RGBA8 readback and scene feature level verification.
- `gpui.text.ime`: monotonic host sequence ordering, `StaleWindow` / `StaleEpoch` rejection, and styled text measurement.

Environments without native OS/GPU libraries record `NOT_RUN` rather than faking `PASS`.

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
