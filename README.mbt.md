# gpui.mbt

Build GPUI-style user interfaces in MoonBit.

`gpui.mbt` gives MoonBit programs a deterministic application/entity model, flex layout and element trees, input routing, scene snapshots, and experimental native/browser hosts. Portable UI state, layout, events, and scene data stay in MoonBit; native backends call platform APIs directly and do not carry a Rust GPUI runtime.

## What you can use today

- **Application state** — `App`, typed `Entity[T]`, scoped updates, subscriptions, explicit notifications, deterministic queued work, and manually advanced timers.
- **Layout and interaction** — deterministic row/column flex layout, recursive layout trees, an opt-in device-scale layout boundary, hit testing, capture/bubble pointer dispatch, stop-propagation, focus state, and portable [scroll state](element/scroll.mbt) and [drag gestures](element/drag.mbt).
- **Scene data** — ordered quads and bounded plain-text items, rectangle clip chains, affine transforms, opacity, and canonical `SceneSnapshot` data. The browser uses its system font; experimental Ubuntu, Windows, and macOS renderers draw documented grayscale subsets. macOS uses CoreText system sans for bounded single-line text; this does not add a general editor. The macOS host also exposes an opt-in bounded text-composition transport for external input methods.
- **Linux text** — merged [PR #27](https://github.com/f4ah6o/gpui.mbt/pull/27) provides copied PangoFT2 measurement, caret, and hit-test geometry; Ubuntu's GLES host now also presents supported plain-text items through grayscale masks. This is not text input, an editor, or a general Linux support claim; see the [Linux text guide](docs/linux-text.md).
- **Semantic capabilities** — one typed operation can be bound to GUI actions, direct MoonBit calls, and optional MCP dispatch with shared domain validation. A checked JavaScript stdio fixture exercises the pinned stateless MCP wire adapter.
- **macOS** — an AppKit + Metal native host with windows, input, clipboard/cursors, scale/resize events, quad and bounded single-line grayscale text presentation, CoreText measurement, an opt-in bounded text-composition transport (`NSTextInputClient`), the optional `text_host` transport consumed by `text_adapter`, and an experimental renderer-recovery path. Real Japanese IME and window-focus qualification remain pending.
- **Ubuntu / Wayland** — a Wayland + EGL/OpenGL ES 2 native host with window lifecycle, input, clipboard/cursor services, scale handling, quad presentation, and bounded grayscale text frames.
- **Windows** — an experimental one-window Win32/D3D11 hardware-or-WARP slice with basic input, quad presentation, bounded grayscale text, a focused single-line text field, and a native fixture that reuses the shared Button model. The private IMM32 text-session ingress is opt-in and default-off; real Japanese IME and Button physical-input qualification remain open. See the [Windows native guide](docs/windows-native.md) and [Button fixture guide](docs/windows-button.md).
- **Browser** — Weekboard, a small website-launch task board using the shared MoonBit app/layout/event/scene model and a Canvas 2D host, plus the retained interaction lab for service and lifecycle proofs.
- **Headless testing** — portable model, layout, event, focus, and scene behavior can be exercised without a window system.

The native and browser hosts are development slices rather than production support. See [status, limits, and roadmap](docs/status.md) for the current boundary.

## Try it

### Headless MoonBit model

```sh
moon test examples/headless
```

The example in [`examples/headless/example.mbt`](examples/headless/example.mbt) updates an entity and notifies its subscribers through the framework-owned update path.

### macOS

On macOS 13+ with Xcode command-line tools:

```sh
./script/build_and_run.sh
```

The demo opens an AppKit window and renders with Metal. Click the quad or press Space to change it. See [the macOS guide](docs/macos-native.md) for build, smoke, and native-test commands.

The [macOS command-palette sample](examples/macos_command_palette/README.md)
composes the shared picker and `TextField` with `MacPaletteTextHost` live
preedit/commit/cancel composition over AppKit/Metal. Run
`./script/build_macos_command_palette.sh --e2e` for its synthetic native event,
Metal pixel, and close/reopen lifecycle checks. This sample does not qualify
physical keyboard input, real Japanese IME (`real_ime: NOT_RUN`), or palette
accessibility.

### Ubuntu / Wayland

After installing the system packages listed in [the Ubuntu guide](docs/ubuntu.md), including PangoFT2 and Fontconfig development packages for the native text renderer:

```sh
sh scripts/prepare_ubuntu.sh
moon run examples/ubuntu --target native
```

The demo opens a Wayland window and presents the shared scene model through EGL/OpenGL ES 2.

### Headless Linux text geometry

Install the native development libraries and fixture fonts listed in the [Linux text guide](docs/linux-text.md), then run:

```sh
sh scripts/test_linux_text.sh
```

This is a separate headless test from the Wayland window/backend smoke. It covers measurement and the private grayscale-mask raster oracle, not GPU text-frame presentation.

### Browser

With Vite+ and a supported Node.js release available:

```sh
vp install --frozen-lockfile
vp dev
```

Open the URL printed by Vite+ to use **Weekboard**: 12 initial tasks across Backlog, In progress, and Done. Search, add tasks, move cards between lanes by drag or buttons, undo changes, and scroll each lane. Narrow viewports show one lane with lane selectors and scroll buttons. Data stays in the current page session; reloading starts again with the sample tasks.

The board's state, filtering, history, layout, hit testing, scrolling, drag gestures, and scene data live in [the portable task-board package](examples/task_board/). The browser hosts the canvas, ordinary HTML search/add controls, and visible-card focus proxies. This is bounded text presentation and a demo-specific accessibility projection, not a complete text editor or general accessibility adapter.

The original interaction lab remains at **`/proof.html`**, linked from Weekboard. It retains the GUI/direct/MCP counter, clipboard, committed-input, legacy-island, and renderer-restoration proofs. Use `vp build` for both pages in `_build/browser-site`. See [the browser guide](docs/browser-demo.md) for limits and separate test commands.

### MCP stdio adapter

Run the compiled MoonBit reference server and its endpoint/drift checks with:

```sh
sh scripts/run_mcp_stdio.sh
sh scripts/test_mcp_stdio.sh
```

See [the MCP adapter guide](docs/mcp-adapter.md) for the supported wire surface and lifecycle limits.

## MoonBit programming model

The headless API can be used independently of a native window backend. This is the same entity update used by the checked example:

```mbt nocheck
pub fn increment(
  app : @core.App,
  entity : @core.Entity[Int32],
) -> Result[Unit, @diagnostics.FrameworkError] {
  app.update(entity, context => {
    match context.get() {
      Err(error) => Err(error)
      Ok(value) =>
        match context.set(value + 1) {
          Err(error) => Err(error)
          Ok(_) => context.notify()
        }
    }
  })
}
```

### Headless layout, input, scene snapshot, and `WindowView`

The full headless pipeline builds a declarative `@element.Element` tree, runs
layout and prepaint, routes focused input through `ElementTree`, emits a
`@scene.SceneSnapshot`, and plugs into `@app.WindowView` (tested end-to-end in
[examples/headless/example_test.mbt](examples/headless/example_test.mbt)):

```mbt nocheck
let root = @element.Element::root(
  1UL,
  @layout.FlexTreeStyle::new(@layout.FlowDirection::column()),
).with_child(
  @element.Element::new(@layout.FlexItem::new(2UL, dim_w, dim_h, leaf_size))
  .with_focusable(true)
  .with_background(Some(bg)),
)
let prepainted = root.request_layout(viewport)?.prepaint()?
let focused = prepainted.tree().with_focus(2UL)?
let _ = focused.dispatch_input_with(key_event, fn(ctx, _ev) { Ok(()) })?
let snapshot = prepainted.paint_snapshot(1.0)?
```

Implement `@app.WindowView` (`handle_event`, `scene`, `after_present`,
`on_idle`) and pass it to `@app.run_window(backend, window, view)` to drive the
same portable view across `@testing.ScriptedBackend` (`platform/testing`) or native hosts
(`macOS`, `ubuntu`, `windows`, `x11`).

Subscriptions are explicitly canceled with `unsubscribe`. Deterministic timer tests use `App::advance_time_by`. Generic entity payloads should use immutable or copy-on-write values; the ownership caveat is documented in [status and limits](docs/status.md).

## Packages

### Application-facing packages

| Package | What it provides |
| --- | --- |
| `app/` | Reusable `WindowView` runtime, sampled metrics, frame validation, close/exit policy and bounded loops |
| `core/` | Application lifetime, entities, scoped contexts, subscriptions, scheduler and timers |
| `primitives/` | Shared geometry, colors, input values, and portable primitives |
| `layout/` | Deterministic flex and bounded grid layout, plus recursive layout trees |
| `element/` | Element trees, hit testing, event routing, focus scopes, scroll state, drag sessions, `UniformList`, and element-to-scene bridging |
| `scene/` | Quad paint commands, `SceneBuilder`, bounded text snapshot items, validation, canonical snapshots, transforms, opacity, and clips |
| `text/` | UTF-16 documents, strict UTF-8 scalar-offset conversion, directional selections, and immutable composition values; no host IME or rendering |
| `text_layout/` | Portable intrinsic text-measurement contract and copied layout/caret/hit values; depends only on `text/` and `primitives/` |
| `controls/button/` | Shared enabled, loading, focus, keyboard/pointer activation, and scene-paint semantics |
| `controls/text_field/` | Bounded single-line document/selection editing, word navigation and deletion, pointer drag selection, double/triple-click word selection from host-published multi-click events, composition transactions, undo/redo and paint items |
| `controls/command_palette/` | Shared bounded command-palette picker, committed-text filtering, focus guard, and `GuiBinding` dispatch |
| `accessibility/` | Portable semantic tree, node identities, roles, state, bounded text value/selection for editable and static text, and `Invoke` action validation |

### Platform backends & host adapters

| Package | What it provides |
| --- | --- |
| `platform/` | Portable backend/window/event contracts plus the macOS backend (`platform/macos`) |
| `platform/macos_app/` | Reusable macOS app-layer CoreText labels, TextField callbacks, cursor state, window startup and the `MacosTextFieldHost` text-host integration |
| `platform/linux_text/` | Linux-only PangoFT2 implementation of copied measurement geometry and a private grayscale-mask raster boundary; native handles stay behind the FFI boundary |
| `platform/windows_app/` | Reusable Windows app-layer DirectWrite labels, TextField callbacks, cursor state and window startup |
| `ubuntu/` | Ubuntu Wayland/EGL/GLES2 native backend |
| `x11/` | Experimental Xlib/EGL/GLES2 native backend |
| `windows/` | Experimental Win32/D3D11 WARP backend slice |
| `text_session/` | Live composition ownership, window/root/field generations, ordered preview/commit/cancel/insert and observed end resolution |
| `text_host/` | Optional native text transport: host-issued epochs, committed document, caret/candidate geometry and ordered events |
| `text_adapter/` | Portable glue between one `TextInputHost` and one live `TextSession`; validates epoch/window, maps observations to session operations, republishes the committed document and caret, and applies already-fetched observations |
| `capability/` | Typed semantic capabilities, validation, schema projection, and registry |
| `mcp/` | Optional modern MCP inventory, schema projection, stateless wire router, and in-process dispatch adapter |
| `migration/host_services/` | Bounded portable service requests/completions and default-deny host-service policy |
| `examples/` | Headless, macOS, Ubuntu, Windows, browser, and MCP stdio fixtures |

## Documentation

- [Documentation index (all 64 docs)](docs/README.md)
- [Issue tracker index (milestones & backlog)](issues/README.md)
- [Status, current limits, and roadmap](docs/status.md)
- [Production-readiness gap register](docs/production-readiness-gaps.md)
- [Product model](docs/product.md)
- [Architecture and dependency boundaries](docs/architecture.md)
- [Portable text value model](docs/text-model.md)
- [Native text host contract](docs/text-host-contract.md)
- [Linux text measurement and Ubuntu grayscale drawing](docs/linux-text.md)
- [GPUI compatibility matrix](docs/compatibility.md)
- [Device-scale layout boundaries](docs/conformance-device-scale.md)
- [macOS native host](docs/macos-native.md)
- [Reusable native application runtime](docs/app-runtime.md)
- [Ubuntu / Wayland host](docs/ubuntu.md)
- [Windows reusable Button fixture](docs/windows-button.md)
- [Reproducible Debian cloud desktop](infra/linux-desktop/README.md)
- [Browser demos and interaction lab](docs/browser-demo.md)
- [MCP adapter and stdio fixture](docs/mcp-adapter.md)
- [Testing strategy and gates](docs/testing.md)
- [Open implementation packets](issues/open/)

## Relationship to GPUI

`gpui.mbt` is an independent MoonBit implementation of GPUI-style programming concepts. GPUI is developed by Zed Industries; this project is not affiliated with or endorsed by Zed Industries. Compatibility is behavioral and conceptual rather than Rust source or binary compatibility. The pinned comparison target and source-provenance rules are documented in [compatibility](docs/compatibility.md) and [provenance](docs/provenance.md).
