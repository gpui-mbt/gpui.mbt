#!/usr/bin/env python3
"""Verify a clean external MoonBit consumer across portable targets.

Supports two consumption modes:
- `workspace` (default): creates an isolated external `moon.work` workspace
  importing the local checkout of `f4ah6o/gpui` at its declared `moon.mod`
  version and syncing `script/macos_text_prebuild.mbtx` for workspace-root
  prebuild hook resolution.
- `mooncakes`: creates a standalone external MoonBit module (no `moon.work`,
  no local path overrides, no copied prebuild scripts) importing the published
  `f4ah6o/gpui@<version>` directly from the Mooncakes registry to verify
  zero-patch consumption.
- `both`: runs both `workspace` and `mooncakes` checks sequentially.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_TARGETS = ("wasm", "wasm-gc", "js", "native")
VALID_MODES = ("workspace", "mooncakes", "both")

PORTABLE_PUBLIC_IMPORTS = (
    ("f4ah6o/gpui/primitives", "primitives"),
    ("f4ah6o/gpui/diagnostics", "diagnostics"),
    ("f4ah6o/gpui/core", "core"),
    ("f4ah6o/gpui/layout", "layout"),
    ("f4ah6o/gpui/element", "element"),
    ("f4ah6o/gpui/keymap", "keymap"),
    ("f4ah6o/gpui/scene", "scene"),
    ("f4ah6o/gpui/text", "text"),
    ("f4ah6o/gpui/text_layout", "text_layout"),
    ("f4ah6o/gpui/text_session", "text_session"),
    ("f4ah6o/gpui/text_host", "text_host"),
    ("f4ah6o/gpui/text_adapter", "text_adapter"),
    ("f4ah6o/gpui/controls/button", "button"),
    ("f4ah6o/gpui/controls/text_field", "text_field"),
    ("f4ah6o/gpui/controls/command_palette", "command_palette"),
    ("f4ah6o/gpui/accessibility", "accessibility"),
    ("f4ah6o/gpui/platform", "platform"),
    ("f4ah6o/gpui/platform/testing", "testing"),
    ("f4ah6o/gpui/app", "app"),
    ("f4ah6o/gpui/capability", "capability"),
    ("f4ah6o/gpui/mcp", "mcp"),
    ("f4ah6o/gpui/migration/host_services", "host_services"),
)

CONSUMER_SOURCE = r'''///|
fn c_rect(w : Double, h : Double) -> @primitives.Rect {
  @primitives.Rect::new(0.0, 0.0, w, h).unwrap()
}

///|
fn c_size(w : Double, h : Double) -> @primitives.Size {
  @primitives.Size::new(w, h).unwrap()
}

///|
fn c_measure(
  doc : @text.TextDocument,
) -> Result[@text_layout.TextMeasurement, @text_field.TextFieldError] {
  let logical = c_rect(200.0, 20.0)
  let carets : Array[@text_layout.CaretGeometry] = []
  let len = doc.utf16_length()
  let mut i = 0
  while i <= len {
    let x = i.to_double() * 8.0
    let r = @primitives.Rect::new(x, 0.0, 0.0, 20.0).unwrap()
    carets.push(@text_layout.CaretGeometry::new(i, true, r, r).unwrap())
    if i < len {
      let code = doc.text()[i].to_int()
      if code >= 0xD800 && code <= 0xDBFF {
        i += 2
      } else {
        i += 1
      }
    } else {
      i += 1
    }
  }
  Ok(
    @text_layout.TextMeasurement::new(
      doc, logical, logical, 16.0, 1, 0, carets,
    ).unwrap(),
  )
}

///|
fn c_admit(
  _doc : @text.TextDocument,
  _m : @text_layout.TextMeasurement,
) -> Result[Unit, @text_field.TextFieldError] {
  Ok(())
}

///|
priv struct ConsumerTextHost {
  queue : @text_host.TextHostQueue
}

///|
impl @text_host.TextInputHost for ConsumerTextHost with begin_text_input(
  self,
  window,
  _field_id,
) {
  self.queue.begin(window)
}

///|
impl @text_host.TextInputHost for ConsumerTextHost with update_text_input(
  self,
  epoch,
  state,
) {
  self.queue.update(epoch, state)
}

///|
impl @text_host.TextInputHost for ConsumerTextHost with cancel_text_input(
  self,
  epoch,
) {
  self.queue.cancel(epoch)
}

///|
impl @text_host.TextInputHost for ConsumerTextHost with end_text_input(
  self,
  epoch,
) {
  self.queue.end(epoch)
}

///|
impl @text_host.TextInputHost for ConsumerTextHost with next_text_input(
  self,
  timeout_ms~ : Int32 = 16,
) {
  ignore(timeout_ms)
  Ok(self.queue.take_text())
}

///|
priv struct ConsumerView {
  mut frames : Int32
}

///|
impl @app.WindowView for ConsumerView with fn handle_event(
  self,
  event,
  _metrics,
) {
  let _ = self
  match event.kind() {
    @platform.CloseRequested => Ok(@app.EventOutcome::close())
    _ => Ok(@app.EventOutcome::none())
  }
}

///|
impl @app.WindowView for ConsumerView with fn scene(self, metrics) {
  let _ = self
  let viewport = metrics.logical_rect().unwrap()
  let builder = @scene.SceneBuilder::new(viewport, metrics.scale()).unwrap()
  let color = @primitives.Color::rgba(32, 96, 160, 255).unwrap()
  ignore(builder.quad(c_rect(40.0, 20.0), color).unwrap())
  Ok(builder.snapshot().unwrap())
}

///|
impl @app.WindowView for ConsumerView with fn after_present(self, _metrics) {
  self.frames += 1
  Ok(@app.EventOutcome::none())
}

///|
impl @app.WindowView for ConsumerView with fn on_idle(_self, _metrics) {
  Ok(@app.EventOutcome::none())
}

///|
test "clean consumer exercises all portable public packages" {
  // Core + diagnostics + capability + mcp + host_services.
  let app = @core.App::new().unwrap()
  app.start().unwrap()
  let entity = app.create_entity(10).unwrap()
  assert_eq(app.read(entity, v => v).unwrap(), 10)

  let desc = @capability.Descriptor::new(
    "consumer.ping",
    "consumer_ping",
    "Consumer Ping",
    @capability.Command,
    @capability.Schema::unit(),
    @capability.Schema::unit(),
    @capability.StateChange,
    false,
    @capability.External,
    None,
    1,
  ).unwrap()
  let cap = @capability.TypedCapability::new(
    desc,
    _ => Ok(()),
    _ => Ok(@capability.Value::unit()),
    _ => Ok(()),
    () => Ok(()),
    _ => Ok(()),
  )
  let registry = @capability.Registry::new_owned(app).unwrap()
  registry.register(cap).unwrap()
  let server = @mcp.ProtocolServer::new(@mcp.Adapter::new(registry))
  let reply = server
    .handle_line(
      "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/list\",\"params\":{\"_meta\":{\"io.modelcontextprotocol/protocolVersion\":\"2026-07-28\",\"io.modelcontextprotocol/clientCapabilities\":{}}}}",
    )
    .unwrap()
  assert_true(reply.contains("consumer_ping"))

  let bridge = @host_services.ServiceBridge::new([
    @host_services.ServiceCapability::new(
      @host_services.Clipboard,
      @host_services.Available,
    ),
  ]).unwrap()
  let scope = bridge.new_scope().unwrap()
  assert_true(bridge.destroy_scope(scope))

  // Layout + element + top-level keymap + scene.
  let style = @layout.FlexTreeStyle::new(@layout.FlowDirection::column())
  let child = @element.Element::new(
    @layout.FlexItem::new(
      2UL,
      @layout.Dimension::points(120.0).unwrap(),
      @layout.Dimension::points(40.0).unwrap(),
      c_size(120.0, 40.0),
    ),
  )
  let root = @element.Element::root(1UL, style).with_child(child)
  let prepainted = root.request_layout(c_size(200.0, 100.0)).unwrap().prepaint().unwrap()
  assert_eq(prepainted.tree().nodes().length(), 2)
  assert_true(prepainted.paint().command_count() >= 0)

  let km = @keymap.Keymap::new()
  let kb = @keymap.KeyBinding::new("ctrl-s", "doc.save", None).unwrap()
  km.add_bindings([kb])
  let dt = @keymap.DispatchTree::new(km)
  let root_node = dt.push_node()
  let dpath = dt.dispatch_path(root_node)
  let ks = @keymap.Keystroke::parse("ctrl-s").unwrap()
  let d_res = dt.dispatch_key([], ks, dpath)
  assert_eq(d_res.bindings().length(), 1)
  assert_eq(d_res.bindings()[0].action, "doc.save")

  // Text + text_session + text_host + text_adapter + controls + accessibility.
  let win = @platform.WindowId::new(1L)
  let empty_doc = @text.TextDocument::new("").unwrap()
  let palette_field = @text_field.TextField::new(
    3UL,
    c_rect(200.0, 32.0),
    14.0,
    empty_doc,
    c_measure,
    c_admit,
  ).unwrap()
  let meta = @command_palette.CommandMetadata::new("cmd.1", "Ping", true).unwrap()
  let palette = @command_palette.CommandPalette::new(
    palette_field,
    [@command_palette.PaletteCommand::new(meta, cap.gui_binding())],
  ).unwrap()
  assert_false(palette.is_open())

  let btn = @button.Button::new(4UL, c_rect(100.0, 32.0), "Save").unwrap()
  assert_eq(btn.label(), "Save")

  let focused_field = @text_field.TextField::new(
    5UL,
    c_rect(200.0, 32.0),
    14.0,
    @text.TextDocument::new("hi").unwrap(),
    c_measure,
    c_admit,
  ).unwrap().with_focus(true).unwrap()
  let session = @text_session.TextSession::new(win, 5UL, focused_field).unwrap()
  let target = session.target().unwrap()
  let receipt = session
    .apply_batch(target, [@text_session.SessionOperation::Insert("!")], c_measure, c_admit)
    .unwrap()
  assert_eq(receipt.snapshot().field().document().text(), "!hi")
  let host : ConsumerTextHost = { queue: @text_host.TextHostQueue::new() }
  let host_session = @text_adapter.start_host_text(session, host, c_rect(8.0, 16.0)).unwrap()
  host.queue.emit(@text_host.Commit(text="OK")).unwrap()
  assert_true(
    @text_adapter.receive_host_text(session, host, host_session, c_measure, c_admit)
    is Ok(@text_adapter.Applied(_)),
  )
  @text_adapter.end_host_text(session, host, host_session).unwrap()

  let a11y = @accessibility.AccessibilityModel::new().unwrap()
  let snap = a11y
    .publish([
      @accessibility.NodeSpec::new(
        1UL,
        None,
        @accessibility.Window,
        "Consumer Window",
        c_rect(400.0, 300.0),
      ),
    ])
    .unwrap()
  assert_eq(snap.nodes().length(), 1)

  // App runtime + multi-window + renderer recovery + scripted backend.
  let backend = @testing.ScriptedBackend::new(300.0, 200.0, 1.0).unwrap()
  let w1 = backend.window()
  let w2 = backend.add_window(320.0, 240.0, 2.0).unwrap()
  backend.fail_next_present(
    @diagnostics.FrameworkError::new(
      @diagnostics.SurfaceLost,
      "present",
      subsystem="consumer",
    ),
  )
  let rec_view = ConsumerView::{ frames: 0 }
  let rec_clock = Ref(0UL)
  let rec_outcome = @app.run_window_with_recovery(
    backend,
    w1,
    rec_view,
    fn(_w) { Ok(()) },
    fn() {
      rec_clock.val += 10UL
      rec_clock.val
    },
    on_renderer_state=fn(state, _err) {
      if state == @app.Ready {
        ignore(backend.enqueue_for(w1, @platform.CloseRequested, 1.0).unwrap())
      }
      Ok(@app.EventOutcome::none())
    },
    max_ticks=Some(16),
  ).unwrap()
  assert_true(rec_outcome.reason() == @app.Destroyed)
  assert_eq(rec_view.frames, 1)

  let mv_backend = @testing.ScriptedBackend::new(300.0, 200.0, 1.0).unwrap()
  let mw1 = mv_backend.window()
  let mw2 = mv_backend.add_window(200.0, 150.0, 1.0).unwrap()
  ignore(mv_backend.enqueue_for(mw1, @platform.CloseRequested, 1.0).unwrap())
  ignore(mv_backend.enqueue_for(mw2, @platform.CloseRequested, 1.0).unwrap())
  let mv_outcome = @app.run_windows(
    mv_backend,
    [(mw1, ConsumerView::{ frames: 0 }), (mw2, ConsumerView::{ frames: 0 })],
    max_ticks=Some(16),
  ).unwrap()
  assert_true(mv_outcome.reason() == @app.Destroyed)
  assert_eq(w2.value(), 2L)

  app.destroy_entity(entity).unwrap()
  ignore(app.run_ready(8).unwrap())
  app.request_stop().unwrap()
}
'''


def read_gpui_version(root: Path = ROOT) -> str:
    manifest = (root / "moon.mod").read_text(encoding="utf-8")
    match = re.search(r'(?m)^version\s*=\s*"([^"]+)"', manifest)
    if match is None:
        raise RuntimeError(f"could not find version in {root / 'moon.mod'}")
    return match.group(1)


def _write_consumer_module(module: Path, version: str) -> None:
    module.mkdir(parents=True, exist_ok=True)
    (module / "moon.mod").write_text(
        'name = "test/clean_consumer"\nversion = "0.0.0"\n'
        f'import {{ "f4ah6o/gpui@{version}", }}\n',
        encoding="utf-8",
    )
    import_lines = "".join(
        f'  "{pkg}" @{alias},\n' if "/" in pkg and not pkg.endswith(alias) else f'  "{pkg}",\n'
        for pkg, alias in PORTABLE_PUBLIC_IMPORTS
    )
    (module / "moon.pkg").write_text(
        "import {\n" + import_lines + '} for "test"\n',
        encoding="utf-8",
    )
    (module / "consumer_test.mbt").write_text(CONSUMER_SOURCE, encoding="utf-8")


def prepare_fixture(workspace: Path, root: Path = ROOT) -> Path:
    """Prepare a local `moon.work` consumer fixture including prebuild path resolution."""
    version = read_gpui_version(root)
    module = workspace / "consumer"
    _write_consumer_module(module, version)
    (workspace / "moon.work").write_text(
        "members = " + json.dumps([str(root), str(module)]) + "\n",
        encoding="utf-8",
    )
    # Moon resolves module prebuild hooks relative to the workspace root.
    (workspace / "script").mkdir(parents=True, exist_ok=True)
    shutil.copyfile(
        root / "script/macos_text_prebuild.mbtx",
        workspace / "script/macos_text_prebuild.mbtx",
    )
    return module


def prepare_mooncakes_fixture(
    workspace: Path,
    root: Path = ROOT,
    *,
    version: str | None = None,
) -> Path:
    """Prepare a standalone Mooncakes registry consumer fixture (zero local overrides)."""
    resolved_version = version if version is not None else read_gpui_version(root)
    module = workspace / "consumer"
    _write_consumer_module(module, resolved_version)
    return module


def run_consumer_tests(
    module: Path,
    targets: list[str],
    *,
    update_registry: bool = False,
) -> None:
    if update_registry:
        updated = subprocess.run(
            ["moon", "update"],
            cwd=module,
            text=True,
            capture_output=True,
            check=False,
        )
        if updated.returncode != 0:
            raise RuntimeError(
                f"moon update failed in clean consumer (exit {updated.returncode}):\n"
                f"{updated.stdout}\n{updated.stderr}"
            )
    for target in targets:
        completed = subprocess.run(
            [
                "moon",
                "test",
                "--target",
                target,
                "--package",
                "test/clean_consumer",
                "--deny-warn",
            ],
            cwd=module,
            text=True,
            capture_output=True,
            check=False,
        )
        if completed.returncode != 0:
            raise RuntimeError(
                f"clean consumer test failed on target {target!r} (exit {completed.returncode}):\n"
                f"{completed.stdout}\n{completed.stderr}"
            )


def parse_targets(raw: str) -> list[str]:
    targets = [part.strip() for part in raw.split(",") if part.strip()]
    if not targets:
        raise ValueError("--targets must list at least one MoonBit target")
    valid = set(DEFAULT_TARGETS)
    for target in targets:
        if target not in valid:
            raise ValueError(f"unsupported target {target!r}; expected subset of {sorted(valid)}")
    return targets


def parse_mode(raw: str) -> list[str]:
    mode = raw.strip().lower()
    if mode not in VALID_MODES:
        raise ValueError(f"unsupported mode {raw!r}; expected one of {sorted(VALID_MODES)}")
    if mode == "both":
        return ["workspace", "mooncakes"]
    return [mode]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--targets",
        default=",".join(DEFAULT_TARGETS),
        help="Comma-separated MoonBit targets to test (default: wasm,wasm-gc,js,native)",
    )
    parser.add_argument(
        "--mode",
        default="workspace",
        choices=VALID_MODES,
        help="Consumption mode: local moon.work ('workspace'), published registry ('mooncakes'), or 'both'.",
    )
    parser.add_argument(
        "--version",
        default=None,
        help="Override f4ah6o/gpui version for 'mooncakes' mode (defaults to root moon.mod version).",
    )
    args = parser.parse_args(argv)
    try:
        targets = parse_targets(args.targets)
        modes = parse_mode(args.mode)
    except ValueError as exc:
        parser.error(str(exc))

    for mode in modes:
        with tempfile.TemporaryDirectory(prefix=f"gpui-clean-consumer-{mode}-") as tmp:
            ws = Path(tmp)
            if mode == "workspace":
                module = prepare_fixture(ws, ROOT)
                run_consumer_tests(module, targets, update_registry=False)
            else:
                module = prepare_mooncakes_fixture(ws, ROOT, version=args.version)
                run_consumer_tests(module, targets, update_registry=True)
    print(f"CLEAN_CONSUMER_PASS modes={','.join(modes)} targets={','.join(targets)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
