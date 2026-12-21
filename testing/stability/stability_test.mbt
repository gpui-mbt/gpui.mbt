///|
fn stability_rect(
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> @primitives.Rect {
  @primitives.Rect::new(x, y, w, h).unwrap()
}

///|
fn stability_size(w : Double, h : Double) -> @primitives.Size {
  @primitives.Size::new(w, h).unwrap()
}

///|
fn stability_point(x : Double, y : Double) -> @primitives.Point {
  @primitives.Point::new(x, y).unwrap()
}

///|
fn stability_color(
  r : Int32,
  g : Int32,
  b : Int32,
  a : Int32,
) -> @primitives.Color {
  @primitives.Color::rgba(r, g, b, a).unwrap()
}

///|
fn stability_error(
  code : @diagnostics.ErrorCode,
  operation : String,
) -> @diagnostics.FrameworkError {
  @diagnostics.FrameworkError::new(
    code,
    operation,
    subsystem="stability",
    backend="scripted",
  )
}

///|
fn stability_measure(
  doc : @text.TextDocument,
) -> Result[@text_layout.TextMeasurement, @text_field.TextFieldError] {
  let len = doc.utf16_length()
  let width = 100.0 + len.to_double() * 8.0
  let logical = stability_rect(0.0, 0.0, width, 20.0)
  let carets : Array[@text_layout.CaretGeometry] = []
  let mut i = 0
  while i <= len {
    let x = i.to_double() * 8.0
    let r = stability_rect(x, 0.0, 0.0, 20.0)
    carets.push(@text_layout.CaretGeometry::new(i, true, r, r).unwrap())
    if i < len {
      let c = doc.text()[i].to_int()
      if c >= 0xD800 && c <= 0xDBFF {
        i += 2
      } else {
        i += 1
      }
    } else {
      i += 1
    }
  }
  Ok(
    @text_layout.TextMeasurement::new(doc, logical, logical, 16.0, 1, 0, carets).unwrap(),
  )
}

///|
fn stability_admit(
  _doc : @text.TextDocument,
  _m : @text_layout.TextMeasurement,
) -> Result[Unit, @text_field.TextFieldError] {
  Ok(())
}

///|
fn stability_hit(
  doc : @text.TextDocument,
  _pt : @primitives.Point,
) -> Result[@text_layout.TextHit, @text_field.TextFieldError] {
  Ok(@text_layout.TextHit::new(doc, 0, 0, 0, true, false).unwrap())
}

///|
priv struct StabilityWindowView {
  mut resize_events : Int32
  mut input_events : Int32
  mut presents : Int32
  close_on_requested : Bool
  mut last_viewport : @primitives.Size?
  mut last_scale : Double
}

///|
fn StabilityWindowView::new(close_on_requested : Bool) -> StabilityWindowView {
  {
    resize_events: 0,
    input_events: 0,
    presents: 0,
    close_on_requested,
    last_viewport: None,
    last_scale: 1.0,
  }
}

///|
impl @app.WindowView for StabilityWindowView with fn handle_event(
  self,
  event,
  metrics,
) {
  let _ = metrics
  match event.kind() {
    @platform.Resized(..) | @platform.ScaleChanged => {
      self.resize_events += 1
      Ok(@app.EventOutcome::repaint())
    }
    @platform.Input(_) => {
      self.input_events += 1
      Ok(@app.EventOutcome::repaint())
    }
    @platform.CloseRequested =>
      if self.close_on_requested {
        Ok(@app.EventOutcome::close())
      } else {
        Ok(@app.EventOutcome::none())
      }
    _ => Ok(@app.EventOutcome::none())
  }
}

///|
impl @app.WindowView for StabilityWindowView with fn scene(self, metrics) {
  self.last_viewport = Some(stability_size(metrics.width(), metrics.height()))
  self.last_scale = metrics.scale()
  let viewport = metrics.logical_rect().unwrap()
  let builder = @scene.SceneBuilder::new(viewport, metrics.scale()).unwrap()
  let quad_w = if metrics.width() > 20.0 {
    metrics.width() - 10.0
  } else {
    10.0
  }
  let quad_h = if metrics.height() > 20.0 {
    metrics.height() - 10.0
  } else {
    10.0
  }
  ignore(
    builder
    .quad(
      stability_rect(5.0, 5.0, quad_w, quad_h),
      stability_color(32, 64, 128, 255),
    )
    .unwrap(),
  )
  Ok(builder.snapshot().unwrap())
}

///|
impl @app.WindowView for StabilityWindowView with fn after_present(
  self,
  _metrics,
) {
  self.presents += 1
  Ok(@app.EventOutcome::none())
}

///|
impl @app.WindowView for StabilityWindowView with fn on_idle(_self, _metrics) {
  Ok(@app.EventOutcome::none())
}

///|
/// Stress scenario 1: repeated entity churn across multiple cycles leaves no
/// live entities, stale handles, or pending notification work.
test "stress 1: repeated entity churn and observation cleanup" {
  let app = @core.App::new().unwrap()
  app.start().unwrap()
  let anchor = app.create_entity(0).unwrap()
  let observed = Ref(0)
  let released = Ref(0)

  let mut cycle = 0
  while cycle < 25 {
    let transient : Array[@core.Entity[Int32]] = []
    let subs : Array[@core.Subscription] = []
    let mut i = 0
    while i < 100 {
      let idx = i
      let entity = app.create_entity(cycle * 100 + idx).unwrap()
      app
      .update(anchor, fn(ctx) {
        let obs_sub = ctx
          .observe(entity, fn(_c) {
            observed.val += 1
            Ok(())
          })
          .unwrap()
        let ev_sub = ctx
          .subscribe(entity, fn(ev) {
            match ev.kind() {
              @core.Released => released.val += 1
              @core.Changed => ()
            }
            Ok(())
          })
          .unwrap()
        subs.push(obs_sub)
        subs.push(ev_sub)
        Ok(())
      })
      .unwrap()
      if idx % 2 == 0 {
        app
        .update(entity, fn(ctx) {
          let current = ctx.get().unwrap()
          ctx.set(current + 1).unwrap()
          ctx.notify().unwrap()
          Ok(())
        })
        .unwrap()
      }
      transient.push(entity)
      i += 1
    }
    let drained = app.run_ready(5000).unwrap()
    assert_true(drained >= 50)
    for entity in transient {
      app.destroy_entity(entity).unwrap()
      assert_false(entity.is_live())
      assert_true(app.read(entity, v => v) is Err(_))
    }
    let released_drained = app.run_ready(5000).unwrap()
    assert_true(released_drained >= 100)
    for sub in subs {
      assert_false(sub.is_active())
    }
    cycle += 1
  }
  assert_eq(observed.val, 25 * 50)
  assert_eq(released.val, 2500)
  assert_eq(app.pending_work(), 0)
  app.destroy_entity(anchor).unwrap()
  ignore(app.run_ready(10).unwrap())
  app.request_stop().unwrap()
  assert_eq(app.pending_work(), 0)
}

///|
/// Stress scenario 2: repeated sequential and concurrent multi-window creation
/// and destruction leaves zero leaked windows or mismatching teardown counts.
test "stress 2: repeated sequential and concurrent window create/destroy" {
  // Sequential window create/use/close cycles.
  let mut total_frames = 0
  let mut cycle = 0
  while cycle < 60 {
    let backend = @testing.ScriptedBackend::new(
      320.0 + (cycle % 5).to_double() * 40.0,
      240.0,
      if cycle % 2 == 0 {
        1.0
      } else {
        2.0
      },
    ).unwrap()
    let win = backend.window()
    ignore(backend.enqueue_for(win, @platform.CloseRequested, 1.0).unwrap())
    let view = StabilityWindowView::new(true)
    let outcome = @app.run_window(backend, win, view, max_ticks=Some(10)).unwrap()
    assert_true(outcome.reason() == @app.Destroyed)
    assert_eq(backend.destroy_count_for(win), 1)
    assert_eq(backend.present_count_for(win), 1)
    total_frames += outcome.frames()
    cycle += 1
  }
  assert_eq(total_frames, 60)

  // Concurrent multi-window pool with staggered closes.
  let backend = @testing.ScriptedBackend::new(400.0, 300.0, 1.0).unwrap()
  let entries : Array[(@platform.WindowId, StabilityWindowView)] = []
  let w0 = backend.window()
  entries.push((w0, StabilityWindowView::new(true)))
  let mut w = 1
  while w < 10 {
    let win = backend
      .add_window(
        300.0 + w.to_double() * 20.0,
        200.0 + w.to_double() * 10.0,
        if w % 2 == 0 {
          2.0
        } else {
          1.0
        },
      )
      .unwrap()
    entries.push((win, StabilityWindowView::new(true)))
    w += 1
  }
  // Close windows in scrambled order.
  let order = [5, 0, 9, 2, 7, 1, 8, 3, 6, 4]
  for idx in order {
    let (win, _) = entries[idx]
    ignore(backend.enqueue_for(win, @platform.CloseRequested, 1.0).unwrap())
  }
  let outcome = @app.run_windows(backend, entries, max_ticks=Some(64)).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(outcome.destroyed_windows(), 10)
  assert_eq(outcome.remaining_windows(), 0)
  for pair in entries {
    let (win, _view) = pair
    assert_eq(backend.destroy_count_for(win), 1)
  }
}

///|
/// Stress scenario 3: high-volume task dispatch/timer scheduling and heavy
/// cancellation churn executes only live tasks and drains pending work to zero.
test "stress 3: task dispatch and timer cancellation churn" {
  let app = @core.App::new().unwrap()
  app.start().unwrap()
  let ran_live = Ref(0)
  let ran_cancelled = Ref(0)
  let live_tasks : Array[@core.Task] = []
  let cancelled_tasks : Array[@core.Task] = []

  let mut i = 0
  while i < 1200 {
    let idx = i
    if idx % 3 == 0 {
      let task = app
        .dispatch(fn(tc) {
          if tc.is_cancel_requested().unwrap() {
            ran_cancelled.val += 1
          } else {
            ran_live.val += 1
          }
          Ok(())
        })
        .unwrap()
      if idx % 9 == 0 {
        live_tasks.push(task)
      } else {
        assert_true(task.cancel())
        cancelled_tasks.push(task)
      }
    } else {
      let delay = (idx % 40).to_uint64() * 5UL
      let task = app
        .schedule_after(delay, fn(tc) {
          if tc.is_cancel_requested().unwrap() {
            ran_cancelled.val += 1
          } else {
            ran_live.val += 1
          }
          Ok(())
        })
        .unwrap()
      if idx % 5 == 0 {
        live_tasks.push(task)
      } else {
        assert_true(task.cancel())
        cancelled_tasks.push(task)
      }
    }
    i += 1
  }

  let mut step = 0
  while step < 25 {
    app.advance_time_by(10UL).unwrap()
    ignore(app.run_ready(500).unwrap())
    step += 1
  }
  assert_eq(app.pending_work(), 0)
  assert_eq(ran_cancelled.val, 0)
  assert_eq(ran_live.val, live_tasks.length())
  for t in live_tasks {
    assert_true(t.status() is @core.Completed)
  }
  for t in cancelled_tasks {
    assert_true(t.status() is @core.Cancelled)
  }
  app.request_stop().unwrap()
}

///|
/// Stress scenario 4: rapid resize & DPI scale transitions update every frame
/// snapshot cleanly to match latest metrics.
test "stress 4: resize and HiDPI scale storm" {
  let backend = @testing.ScriptedBackend::new(800.0, 600.0, 1.0).unwrap()
  let win = backend.window()
  let scales = [1.0, 1.5, 2.0, 3.0]
  let mut expected_w = 800.0
  let mut expected_h = 600.0
  let mut expected_scale = 1.0

  let mut i = 0
  while i < 240 {
    expected_w = 400.0 + (i * 17 % 900).to_double()
    expected_h = 300.0 + (i * 23 % 700).to_double()
    expected_scale = scales[i % scales.length()]
    backend
    .set_metrics_for(win, expected_w, expected_h, expected_scale)
    .unwrap()
    ignore(
      backend
      .enqueue_for(
        win,
        @platform.Resized(width=expected_w, height=expected_h),
        expected_scale,
      )
      .unwrap(),
    )
    if i % 4 == 0 {
      ignore(
        backend
        .enqueue_for(win, @platform.ScaleChanged, expected_scale)
        .unwrap(),
      )
    }
    i += 1
  }
  ignore(
    backend.enqueue_for(win, @platform.CloseRequested, expected_scale).unwrap(),
  )

  let view = StabilityWindowView::new(true)
  let outcome = @app.run_window(backend, win, view, max_ticks=Some(1000)).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(view.resize_events, 300)
  assert_true(view.presents >= 1)
  assert_true(
    view.last_viewport == Some(stability_size(expected_w, expected_h)),
  )
  assert_eq(view.last_scale, expected_scale)
  let final_snapshot = backend.last_present_for(win).unwrap()
  assert_eq(final_snapshot.viewport().size().width(), expected_w)
  assert_eq(final_snapshot.viewport().size().height(), expected_h)
  assert_eq(final_snapshot.scale(), expected_scale)
  assert_eq(backend.destroy_count_for(win), 1)
}

///|
/// Stress scenario 5: high-volume pointer, scroll, keyboard, Button, TextField,
/// and CommandPalette input storm preserves invariants without stuck state.
test "stress 5: pointer, keymap, button, text field, and palette input storm" {
  // Window ingress storm.
  let backend = @testing.ScriptedBackend::new(640.0, 480.0, 1.0).unwrap()
  let win = backend.window()
  let mods_none = @primitives.Modifiers::none()

  let mut btn = @button.Button::new(
      1UL,
      stability_rect(10.0, 10.0, 120.0, 36.0),
      "Run",
    )
    .unwrap()
    .with_focus(true)
  let mut activations = 0

  let doc = @text.TextDocument::new("query").unwrap()
  let mut field = @text_field.TextField::new(
      2UL,
      stability_rect(10.0, 60.0, 300.0, 36.0),
      14.0,
      doc,
      stability_measure,
      stability_admit,
    )
    .unwrap()
    .with_focus(true)
    .unwrap()

  let app = @core.App::new().unwrap()
  app.start().unwrap()
  let palette_invoked = Ref(0)
  let desc = @capability.Descriptor::new(
    "stability.cmd",
    "stability_cmd",
    "Stability Command",
    @capability.Command,
    @capability.Schema::unit(),
    @capability.Schema::unit(),
    @capability.StateChange,
    false,
    @capability.Local,
    None,
    1,
  ).unwrap()
  let cap = @capability.TypedCapability::new(
    desc,
    _ => Ok(()),
    _ => Ok(@capability.Value::unit()),
    _ => {
      palette_invoked.val += 1
      Ok(())
    },
    () => Ok(()),
    _ => Ok(()),
  )
  let registry = @capability.Registry::new_owned(app).unwrap()
  registry.register(cap).unwrap()
  let meta = @command_palette.CommandMetadata::new("cmd.run", "Run", true).unwrap()
  let empty_palette_doc = @text.TextDocument::new("").unwrap()
  let palette_field = @text_field.TextField::new(
    20UL,
    stability_rect(10.0, 60.0, 300.0, 36.0),
    14.0,
    empty_palette_doc,
    stability_measure,
    stability_admit,
  ).unwrap()
  let palette = @command_palette.CommandPalette::new(palette_field, [
    @command_palette.PaletteCommand::new(meta, cap.gui_binding()),
  ]).unwrap()
  let tree_ref = Ref(
    @element.ElementTree::new([
      @element.ElementNode::new(
        10UL,
        None,
        stability_rect(0.0, 0.0, 640.0, 480.0),
      ),
      @element.ElementNode::new(
        20UL,
        Some(10UL),
        stability_rect(10.0, 60.0, 300.0, 36.0),
      ).with_focusable(true),
    ]).unwrap(),
  )
  palette.open(tree_ref).unwrap()

  let keymap = @keymap.Keymap::new()
  let b1 = @keymap.KeyBinding::new("ctrl-k", "palette", Some("Workspace"))
  let b2 = @keymap.KeyBinding::new("ctrl-g g", "go.top", Some("Editor"))
  keymap.add_bindings([b1.unwrap(), b2.unwrap()])
  let ks_ctrl_g = @keymap.Keystroke::parse("ctrl-g").unwrap()
  let ks_g = @keymap.Keystroke::parse("g").unwrap()
  let ks_ctrl_k = @keymap.Keystroke::parse("ctrl-k").unwrap()
  let ctx_ws = @keymap.KeyContext::parse("Workspace").unwrap()
  let ctx_ed = @keymap.KeyContext::parse("Editor").unwrap()
  let dispatch_tree = @keymap.DispatchTree::new(keymap)
  let _ = dispatch_tree.push_node()
  dispatch_tree.set_key_context(ctx_ws)
  let ed_node = dispatch_tree.push_node()
  dispatch_tree.set_key_context(ctx_ed)
  let dispatch_path = dispatch_tree.dispatch_path(ed_node)
  let mut pending_keys : Array[@keymap.Keystroke] = []

  let inside = stability_point(50.0, 25.0)
  let outside = stability_point(500.0, 400.0)
  let mut step = 0
  while step < 500 {
    let ev = match step % 5 {
      0 =>
        @primitives.PointerMoved(
          position=if step % 2 == 0 { inside } else { outside },
        )
      1 =>
        @primitives.PointerButtonPressed(
          position=inside,
          button=@primitives.Primary,
          modifiers=mods_none,
        )
      2 =>
        @primitives.PointerButtonReleased(
          position=inside,
          button=@primitives.Primary,
          modifiers=mods_none,
        )
      3 =>
        @primitives.Scroll(
          position=inside,
          delta=stability_point(0.0, 12.0),
          modifiers=mods_none,
        )
      _ =>
        @primitives.KeyPressed(
          key=@primitives.Character("a"),
          modifiers=mods_none,
          repeat=false,
        )
    }
    ignore(backend.enqueue_for(win, @platform.Input(ev), 1.0).unwrap())

    let (next_btn, btn_out) = btn.handle_input(ev)
    btn = next_btn
    if btn_out.effect() == @button.Activated {
      activations += 1
    }

    if step % 10 < 8 {
      let key_ev = if step % 2 == 0 {
        @primitives.KeyPressed(
          key=@primitives.Character("x"),
          modifiers=mods_none,
          repeat=false,
        )
      } else {
        @primitives.KeyPressed(
          key=@primitives.Backspace,
          modifiers=mods_none,
          repeat=false,
        )
      }
      let (next_field, _) = field
        .handle_input(key_ev, stability_measure, stability_admit, stability_hit)
        .unwrap()
      field = next_field
    }

    let ks = if step % 3 == 0 {
      ks_ctrl_g
    } else if step % 3 == 1 {
      ks_g
    } else {
      ks_ctrl_k
    }
    let res = dispatch_tree.dispatch_key(pending_keys, ks, dispatch_path)
    pending_keys = res.pending()
    step += 1
  }

  // Ensure release settles press state and CommandPalette closes cleanly.
  let (settled_btn, _) = btn.handle_input(
    @primitives.PointerButtonReleased(
      position=inside,
      button=@primitives.Primary,
      modifiers=mods_none,
    ),
  )
  assert_false(settled_btn.is_pressed())
  assert_true(activations >= 90)
  let _ = palette
    .handle_input(
      @primitives.KeyPressed(
        key=@primitives.Character("r"),
        modifiers=mods_none,
        repeat=false,
      ),
      stability_measure,
      stability_admit,
      stability_hit,
    )
    .unwrap()
  assert_true(palette.blur().unwrap() is @command_palette.Closed(..))
  palette.finish_close(palette.open_epoch(), tree_ref).unwrap()
  assert_false(palette.is_open())

  ignore(backend.enqueue_for(win, @platform.CloseRequested, 1.0).unwrap())
  let view = StabilityWindowView::new(true)
  let outcome = @app.run_window(backend, win, view, max_ticks=Some(1000)).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(view.input_events, 500)
  app.request_stop().unwrap()
  assert_false(registry.is_alive())
}

///|
/// Stress scenario 6: long multilingual documents (ASCII + Japanese + emoji)
/// maintain UTF-8/UTF-16 offsets, slice round-trips, and composition invariants.
test "stress 6: long multilingual document and composition stress" {
  // Build ~8 KB multilingual document in TextDocument.
  let buf = StringBuilder()
  let mut i = 0
  while i < 320 {
    buf.write_string("abc日本語😀")
    i += 1
  }
  let mut doc = @text.TextDocument::new(buf.to_string()).unwrap()
  assert_true(doc.utf8_length().unwrap() > 4096)

  let total_u16 = doc.utf16_length()
  let sel = @text.TextSelection::new(0, total_u16).unwrap()
  doc = doc.with_selection(sel).unwrap()
  let full_slice = doc.slice(doc.selection().normalized_range()).unwrap()
  assert_eq(full_slice, doc.text())

  // Verify UTF-8 <-> UTF-16 offset round-trip on multi-byte boundaries.
  let mut u16_pos = 0
  while u16_pos <= total_u16 {
    let u8_pos = doc.utf8_offset(u16_pos).unwrap()
    let rt_u16 = doc.utf16_offset(u8_pos).unwrap()
    assert_eq(rt_u16, u16_pos)
    u16_pos += 150
  }

  // Exercise TextField up to just below its 4096-byte cap with multilingual edits & IME commits.
  let small_doc = @text.TextDocument::new("初期値").unwrap()
  let mut field = @text_field.TextField::new(
      1UL,
      stability_rect(0.0, 0.0, 600.0, 40.0),
      14.0,
      small_doc,
      stability_measure,
      stability_admit,
    )
    .unwrap()
    .with_focus(true)
    .unwrap()

  let mut edits = 0
  while edits < 80 {
    field = field
      .update_composition_utf8(
        "かな", 0, 3, stability_measure, stability_admit,
      )
      .unwrap()
    field = field
      .commit_composition("漢😀", stability_measure, stability_admit)
      .unwrap()
    assert_false(field.is_composing())
    edits += 1
  }
  assert_true(field.document().utf8_length().unwrap() <= 4096)
  // Overflowing past 4096 UTF-8 bytes must reject cleanly without corrupting field state.
  assert_true(
    field.replace_selection(buf.to_string(), stability_measure, stability_admit)
    is Err(@text_field.TextTooLarge),
  )
}

///|
/// Stress scenario 7: large 1,000+ node ElementTree and FlexTree layout/paint/prune
/// runs without quadratic stalls or invalid boxes.
test "stress 7: large element tree layout, prepaint, hit-test, and paint" {
  let root_style = @layout.FlexTreeStyle::new(@layout.FlowDirection::column())
  let row_style = @layout.FlexTreeStyle::new(@layout.FlowDirection::row())
  let mut root = @element.Element::root(1UL, root_style)

  let mut next_id = 2UL
  let mut g = 0
  while g < 25 {
    let group_id = next_id
    next_id += 1UL
    let group_item = @layout.FlexItem::new(
      group_id,
      @layout.Dimension::points(800.0).unwrap(),
      @layout.Dimension::auto(),
      stability_size(0.0, 0.0),
    )
    let mut group = @element.Element::new(group_item).with_children_style(
      row_style,
    )
    let mut c = 0
    while c < 40 {
      let leaf_id = next_id
      next_id += 1UL
      let leaf_item = @layout.FlexItem::new(
        leaf_id,
        @layout.Dimension::points(18.0).unwrap(),
        @layout.Dimension::points(18.0).unwrap(),
        stability_size(18.0, 18.0),
      )
      let mut leaf = @element.Element::new(leaf_item).with_background(
        Some(stability_color(10 + c % 200, 40, 80, 255)),
      )
      if c % 5 == 0 {
        leaf = leaf.with_focusable(true).with_tab_stop(true)
      }
      group = group.with_child(leaf)
      c += 1
    }
    root = root.with_child(group)
    g += 1
  }
  let owner_id = next_id
  let ref_id = next_id + 1UL
  let wrapper_id = next_id + 2UL
  let popup_id = next_id + 3UL
  let ref_leaf = @element.Element::new(
    @layout.FlexItem::new(
      ref_id,
      @layout.Dimension::points(80.0).unwrap(),
      @layout.Dimension::points(24.0).unwrap(),
      stability_size(80.0, 24.0),
    )
    .with_flex(0.0, 0.0)
    .unwrap(),
  )
  let overlay_child = @element.Element::new(
    @layout.FlexItem::new(
      popup_id,
      @layout.Dimension::points(80.0).unwrap(),
      @layout.Dimension::points(24.0).unwrap(),
      stability_size(80.0, 24.0),
    ),
  ).with_background(Some(stability_color(200, 180, 40, 255)))
  let overlay = @element.Element::anchored_after(
      wrapper_id,
      ref_id,
      overlay_child,
      @element.BottomLeft,
      @element.Local,
      stability_point(0.0, 4.0),
    )
    .unwrap()
    .deferred(priority=1)
    .unwrap()
  let anchored_owner = @element.Element::new(
      @layout.FlexItem::new(
        owner_id,
        @layout.Dimension::auto(),
        @layout.Dimension::auto(),
        stability_size(0.0, 0.0),
      ),
    )
    .with_children_style(
      @layout.FlexTreeStyle::new(@layout.FlowDirection::column()).with_align(
        @layout.AlignItems::start(),
      ),
    )
    .with_child(ref_leaf)
    .with_child(overlay)
  root = root.with_child(anchored_owner)

  let requested = root.request_layout(stability_size(800.0, 600.0)).unwrap()
  let prepainted = requested.prepaint().unwrap()
  let tree = prepainted.tree()
  let before_prune = tree.nodes().length()
  assert_true(before_prune >= 1 + 25 + 25 * 40)
  let focused = tree.focus_next().unwrap()
  assert_true(focused.focused() is Some(_))
  let pruned = focused.without_subtree(2UL).unwrap()
  assert_eq(pruned.nodes().length(), before_prune - 41)
  let scene = prepainted.paint()
  assert_true(scene.command_count() >= 1000)
  let snap = prepainted.paint_snapshot(2.0).unwrap()
  assert_true(snap.items().length() >= 1000)
  assert_true(snap.canonical_json().length() > 1000)
}

///|
/// Stress scenario 8: renderer resource churn and simulated surface/device loss
/// recovery cycles recover cleanly and transition to Unavailable on exhaustion.
test "stress 8: renderer resource churn and surface loss recovery" {
  // Churn resources, clip chains, and SceneSnapshots.
  let viewport = stability_rect(0.0, 0.0, 400.0, 300.0)
  let img_rect = stability_rect(10.0, 10.0, 64.0, 64.0)
  let hex = [
    "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f",
  ]
  let mut frame = 0
  while frame < 100 {
    let rid = (frame + 1).to_uint64()
    let hi = hex[frame / 16 % 16]
    let lo = hex[frame % 16]
    let sha = "00000000000000000000000000000000000000000000000000000000000000" +
      hi +
      lo
    let img = @scene.ImageData::new(sha, 64, 64, 1).unwrap()
    let res = @scene.SceneResource::image(rid, img)
    let clip = @scene.ClipChain::new(1, [viewport])
    let item = @scene.SceneItem::image(
      (frame * 2 + 1).to_uint64(),
      rid,
      0,
      img_rect,
      img_rect,
      @scene.AffineTransform::identity(),
      1.0,
      Some(1),
    ).unwrap()
    let quad = @scene.SceneItem::quad(
      (frame * 2 + 2).to_uint64(),
      viewport,
      stability_color(20, 30, 40, 255),
      @scene.AffineTransform::identity(),
      1.0,
      None,
    ).unwrap()
    let snap = @scene.SceneSnapshot::new(viewport, 2.0, [res], [clip], [
      quad, item,
    ]).unwrap()
    assert_eq(snap.resources().length(), 1)
    assert_eq(snap.items().length(), 2)
    frame += 1
  }

  // Repeated recoverable SurfaceLost/DeviceLost events succeed through run_window_with_recovery.
  let backend = @testing.ScriptedBackend::new(200.0, 150.0, 2.0).unwrap()
  let win = backend.window()
  backend.fail_next_present(
    stability_error(@diagnostics.SurfaceLost, "present"),
  )
  let view = StabilityWindowView::new(true)
  let states : Array[@app.RendererState] = []
  let recover_calls = Ref(0)
  let clock = Ref(0UL)
  let outcome = @app.run_window_with_recovery(
    backend,
    win,
    view,
    fn(_w) {
      recover_calls.val += 1
      Ok(())
    },
    fn() {
      clock.val += 50UL
      clock.val
    },
    on_renderer_state=fn(state, _err) {
      states.push(state)
      if state == @app.Ready {
        if recover_calls.val == 1 {
          backend.fail_next_present(
            stability_error(@diagnostics.DeviceLost, "present"),
          )
          ignore(
            backend
            .enqueue_for(win, @platform.Resized(width=220.0, height=160.0), 2.0)
            .unwrap(),
          )
        } else if recover_calls.val >= 2 {
          ignore(
            backend.enqueue_for(win, @platform.CloseRequested, 2.0).unwrap(),
          )
        }
      }
      Ok(@app.EventOutcome::none())
    },
    max_ticks=Some(32),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(recover_calls.val, 2)
  assert_true(states.length() >= 4)
  assert_eq(backend.destroy_count_for(win), 1)

  // Exhaustion transitions cleanly to Unavailable and keeps the window closing cleanly.
  let fail_backend = @testing.ScriptedBackend::new(200.0, 150.0, 1.0).unwrap()
  let fail_win = fail_backend.window()
  fail_backend.fail_next_present(
    stability_error(@diagnostics.SurfaceLost, "present"),
  )
  let fail_view = StabilityWindowView::new(true)
  let fail_states : Array[@app.RendererState] = []
  let fail_clock = Ref(0UL)
  let fail_outcome = @app.run_window_with_recovery(
    fail_backend,
    fail_win,
    fail_view,
    fn(_w) { Err(stability_error(@diagnostics.SurfaceLost, "recover")) },
    fn() {
      fail_clock.val += 250UL
      fail_clock.val
    },
    on_renderer_state=fn(state, _err) {
      fail_states.push(state)
      if state == @app.Unavailable {
        ignore(
          fail_backend
          .enqueue_for(fail_win, @platform.CloseRequested, 1.0)
          .unwrap(),
        )
      }
      Ok(@app.EventOutcome::none())
    },
    max_ticks=Some(16),
  ).unwrap()
  assert_true(fail_outcome.reason() == @app.Destroyed)
  assert_true(fail_states[fail_states.length() - 1] == @app.Unavailable)
  assert_eq(fail_backend.destroy_count_for(fail_win), 1)
}
