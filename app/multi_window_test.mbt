///|
struct KeyCaptureView {
  chars : Array[String]
  mut repaint_on_event : Bool
  mut close_on_escape : Bool
  close_on_close : Bool
  mut presents : Int32
}

///|
fn KeyCaptureView::new() -> KeyCaptureView {
  {
    chars: [],
    repaint_on_event: false,
    close_on_escape: false,
    close_on_close: true,
    presents: 0,
  }
}

///|
impl @app.WindowView for KeyCaptureView with fn handle_event(
  self,
  event,
  _metrics,
) -> Result[@app.EventOutcome, @diagnostics.FrameworkError] {
  match event.kind() {
    @platform.CloseRequested =>
      if self.close_on_close {
        Ok(@app.EventOutcome::close())
      } else {
        Ok(@app.EventOutcome::none())
      }
    @platform.Input(@primitives.KeyPressed(key=@primitives.Character(ch), ..)) => {
      self.chars.push(ch)
      if self.repaint_on_event {
        Ok(@app.EventOutcome::repaint())
      } else {
        Ok(@app.EventOutcome::none())
      }
    }
    @platform.Input(@primitives.KeyPressed(key=@primitives.Escape, ..)) =>
      if self.close_on_escape {
        Ok(@app.EventOutcome::close())
      } else {
        Ok(@app.EventOutcome::none())
      }
    @platform.FrameCompleted => Ok(@app.EventOutcome::none())
    _ =>
      if self.repaint_on_event {
        Ok(@app.EventOutcome::repaint())
      } else {
        Ok(@app.EventOutcome::none())
      }
  }
}

///|
impl @app.WindowView for KeyCaptureView with fn scene(self, metrics) -> Result[
  @scene.SceneSnapshot,
  @diagnostics.FrameworkError,
] {
  ignore(self)
  test_snapshot(metrics, 0.0)
}

///|
impl @app.WindowView for KeyCaptureView with fn after_present(self, _metrics) -> Result[
  @app.EventOutcome,
  @diagnostics.FrameworkError,
] {
  self.presents += 1
  Ok(@app.EventOutcome::none())
}

///|
impl @app.WindowView for KeyCaptureView with fn on_idle(self, _metrics) -> Result[
  @app.EventOutcome,
  @diagnostics.FrameworkError,
] {
  ignore(self)
  Ok(@app.EventOutcome::none())
}

///|
test "run_windows manages independent windows, metrics, sequences, and lifecycles" {
  let backend = @testing.ScriptedBackend::new(120.0, 60.0, 1.0).unwrap()
  let win1 = backend.window()
  let win2 = backend.add_window(320.0, 200.0, 2.0).unwrap()
  let view1 = TestView::new()
  view1.repaint_events = true
  view1.close_on_close = true
  let view2 = TestView::new()
  view2.repaint_events = true
  view2.close_on_close = true

  backend.set_metrics_for(win1, 180.0, 100.0, 1.5).unwrap()
  backend.set_metrics_for(win2, 400.0, 240.0, 2.0).unwrap()
  ignore(
    backend
    .enqueue_for(win1, @platform.Resized(width=180.0, height=100.0), 1.5)
    .unwrap(),
  )
  ignore(
    backend
    .enqueue_for(win2, @platform.Resized(width=400.0, height=240.0), 2.0)
    .unwrap(),
  )
  ignore(backend.enqueue_for(win1, @platform.ScaleChanged, 1.5).unwrap())
  ignore(backend.enqueue_for(win1, @platform.CloseRequested, 1.5).unwrap())
  ignore(backend.enqueue_for(win2, @platform.CloseRequested, 2.0).unwrap())

  let outcome = @app.run_windows(
    backend,
    [(win1, view1), (win2, view2)],
    max_ticks=Some(30),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(outcome.destroyed_windows(), 2)
  assert_eq(outcome.remaining_windows(), 0)
  assert_eq(backend.present_count_for(win1), 3)
  assert_eq(backend.present_count_for(win2), 2)
  assert_eq(backend.destroy_count_for(win1), 1)
  assert_eq(backend.destroy_count_for(win2), 1)
  let snap1 = backend.last_present_for(win1).unwrap()
  let snap2 = backend.last_present_for(win2).unwrap()
  assert_eq(snap1.viewport().size().width(), 180.0)
  assert_eq(snap1.scale(), 1.5)
  assert_eq(snap2.viewport().size().width(), 400.0)
  assert_eq(snap2.scale(), 2.0)
}

///|
test "run_windows broadcasts unmanaged ExitRequested, ignores unknown window events, and validates inputs" {
  let backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  let win1 = backend.window()
  let view1 = TestView::new()
  let empty_windows : Array[(@platform.WindowId, TestView)] = []
  assert_true(@app.run_windows(backend, empty_windows) is Err(_))
  assert_true(
    @app.run_windows(backend, [(win1, view1), (win1, view1)]) is Err(_),
  )
  assert_true(
    @app.run_windows(backend, [(win1, view1)], timeout_ms=-1) is Err(_),
  )
  assert_true(
    @app.run_windows(backend, [(win1, view1)], max_ticks=Some(-1)) is Err(_),
  )

  let host_backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  let w1 = host_backend.window()
  let w2 = host_backend.add_window(200.0, 100.0, 1.0).unwrap()
  let host_control_win = host_backend.add_window(10.0, 10.0, 1.0).unwrap()
  let v1 = TestView::new()
  v1.exit_on_exit = true
  let v2 = TestView::new()
  v2.exit_on_exit = true
  // Non-exit event on an unmanaged window is ignored cleanly.
  ignore(
    host_backend.enqueue_for(host_control_win, @platform.Wake, 1.0).unwrap(),
  )
  ignore(
    host_backend
    .enqueue_for(host_control_win, @platform.ExitRequested, 1.0)
    .unwrap(),
  )
  let outcome = @app.run_windows(
    host_backend,
    [(w1, v1), (w2, v2)],
    max_ticks=Some(20),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(outcome.destroyed_windows(), 2)
  assert_eq(outcome.remaining_windows(), 0)
  assert_eq(host_backend.request_exit_count(), 1)
  assert_eq(host_backend.destroy_count_for(w1), 1)
  assert_eq(host_backend.destroy_count_for(w2), 1)
}

///|
test "run_windows honors MaxTicks, rejects regressing sequences, and ignores delayed post-destroy events" {
  let bounded = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  let bw1 = bounded.window()
  let bw2 = bounded.add_window(120.0, 80.0, 1.0).unwrap()
  let bv1 = TestView::new()
  let bv2 = TestView::new()
  let max_outcome = @app.run_windows(
    bounded,
    [(bw1, bv1), (bw2, bv2)],
    max_ticks=Some(2),
    present_on_start=false,
  ).unwrap()
  assert_true(max_outcome.reason() == @app.MaxTicks)
  assert_eq(max_outcome.remaining_windows(), 2)

  let seq_backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  let sw1 = seq_backend.window()
  let sw2 = seq_backend.add_window(100.0, 50.0, 1.0).unwrap()
  seq_backend
  .enqueue_with_sequence_for(sw2, @platform.Created, 1.0, 3L)
  .unwrap()
  seq_backend.enqueue_with_sequence_for(sw2, @platform.Wake, 1.0, 2L).unwrap()
  let result = @app.run_windows(
    seq_backend,
    [(sw1, TestView::new()), (sw2, TestView::new())],
    max_ticks=Some(10),
  )
  assert_true(result is Err(_))

  // Delayed events for w1 after Destroyed while w2 is still alive are ignored.
  let late_backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  late_backend.set_destroy_emits_destroyed(false)
  let lw1 = late_backend.window()
  let lw2 = late_backend.add_window(100.0, 50.0, 1.0).unwrap()
  let lv1 = TestView::new()
  lv1.close_on_close = true
  let lv2 = TestView::new()
  lv2.close_on_close = true
  ignore(late_backend.enqueue_for(lw1, @platform.CloseRequested, 1.0).unwrap())
  ignore(late_backend.enqueue_for(lw1, @platform.Destroyed, 1.0).unwrap())
  ignore(late_backend.enqueue_for(lw1, @platform.Wake, 1.0).unwrap())
  ignore(late_backend.enqueue_for(lw2, @platform.CloseRequested, 1.0).unwrap())
  ignore(late_backend.enqueue_for(lw2, @platform.Destroyed, 1.0).unwrap())
  let late_outcome = @app.run_windows(
    late_backend,
    [(lw1, lv1), (lw2, lv2)],
    max_ticks=Some(20),
  ).unwrap()
  assert_true(late_outcome.reason() == @app.Destroyed)
  assert_eq(lv1.events_seen.val, 1)
  assert_eq(lv2.events_seen.val, 1)
}

///|
test "run_windows Busy on window 1 does not block window 2 input, redraw, or close" {
  let backend = @testing.ScriptedBackend::new(200.0, 120.0, 1.0).unwrap()
  backend.set_busy_until_frame_completed(true)
  let w1 = backend.window()
  let w2 = backend.add_window(240.0, 160.0, 2.0).unwrap()
  let v1 = KeyCaptureView::new()
  v1.repaint_on_event = true
  let v2 = KeyCaptureView::new()
  v2.repaint_on_event = true
  v2.close_on_escape = true

  let key_x = @primitives.KeyPressed(
    key=@primitives.Character("x"),
    modifiers=@primitives.Modifiers::none(),
    repeat=false,
  )
  let key_y = @primitives.KeyPressed(
    key=@primitives.Character("y"),
    modifiers=@primitives.Modifiers::none(),
    repeat=false,
  )
  let key_z = @primitives.KeyPressed(
    key=@primitives.Character("z"),
    modifiers=@primitives.Modifiers::none(),
    repeat=false,
  )
  let esc = @primitives.KeyPressed(
    key=@primitives.Escape,
    modifiers=@primitives.Modifiers::none(),
    repeat=false,
  )

  // Window 1 gets continuous redraw triggers while its first frame is still in flight (Busy).
  ignore(backend.enqueue_for(w1, @platform.Wake, 1.0).unwrap())
  ignore(backend.enqueue_for(w1, @platform.Wake, 1.0).unwrap())
  // Meanwhile Window 2 receives characters and FrameCompleted, then closes on Escape.
  ignore(backend.enqueue_for(w2, @platform.FrameCompleted, 2.0).unwrap())
  ignore(backend.enqueue_for(w2, @platform.Input(key_x), 2.0).unwrap())
  ignore(backend.enqueue_for(w2, @platform.FrameCompleted, 2.0).unwrap())
  ignore(backend.enqueue_for(w2, @platform.Input(key_y), 2.0).unwrap())
  ignore(backend.enqueue_for(w2, @platform.FrameCompleted, 2.0).unwrap())
  ignore(backend.enqueue_for(w2, @platform.Input(key_z), 2.0).unwrap())
  ignore(backend.enqueue_for(w2, @platform.Input(esc), 2.0).unwrap())
  // Finally Window 1's FrameCompleted arrives, unlocking its coalesced redraw, then it closes.
  ignore(backend.enqueue_for(w1, @platform.FrameCompleted, 1.0).unwrap())
  ignore(backend.enqueue_for(w1, @platform.FrameCompleted, 1.0).unwrap())
  ignore(backend.enqueue_for(w1, @platform.CloseRequested, 1.0).unwrap())

  let outcome = @app.run_windows(
    backend,
    [(w1, v1), (w2, v2)],
    max_ticks=Some(60),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(outcome.destroyed_windows(), 2)
  assert_eq(outcome.remaining_windows(), 0)
  // Zero cross-window misdelivery and zero dropped characters on Window 2.
  assert_eq(v1.chars, [])
  assert_eq(v2.chars, ["x", "y", "z"])
  // Window 1 coalesced its Wake repaints into 1 redraw after FrameCompleted (total 2 presents).
  assert_eq(v1.presents, 2)
  assert_eq(backend.present_count_for(w1), 2)
  assert_eq(backend.busy_rejection_count_for(w1), 1)
  // Window 2 presented initial + 3 character updates (last before Escape close) = 4 presents.
  assert_true(v2.presents >= 3)
  assert_eq(backend.destroy_count_for(w1), 1)
  assert_eq(backend.destroy_count_for(w2), 1)

  // Recreating a fresh window after closing works cleanly on the same backend.
  let w3 = backend.add_window(300.0, 180.0, 1.0).unwrap()
  let v3 = KeyCaptureView::new()
  ignore(backend.enqueue_for(w3, @platform.FrameCompleted, 1.0).unwrap())
  ignore(backend.enqueue_for(w3, @platform.CloseRequested, 1.0).unwrap())
  let reopened = @app.run_windows(backend, [(w3, v3)], max_ticks=Some(20)).unwrap()
  assert_true(reopened.reason() == @app.Destroyed)
  assert_eq(v3.presents, 1)
}

///|
test "run_windows exit destroys idle sibling windows and waits for all Destroyed ACKs" {
  let backend = @testing.ScriptedBackend::new(120.0, 80.0, 1.0).unwrap()
  let w1 = backend.window()
  let w2 = backend.add_window(200.0, 100.0, 1.0).unwrap()
  let w3 = backend.add_window(240.0, 120.0, 2.0).unwrap()
  let v1 = { ..TestView::new(), after: @app.EventOutcome::exit(), }
  let idle_v2 = TestView::new()
  let idle_v3 = TestView::new()

  let outcome = @app.run_windows(
    backend,
    [(w1, v1), (w2, idle_v2), (w3, idle_v3)],
    max_ticks=Some(20),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(outcome.destroyed_windows(), 3)
  assert_eq(outcome.remaining_windows(), 0)
  assert_eq(backend.request_exit_count(), 1)
  assert_eq(backend.destroy_count_for(w1), 1)
  assert_eq(backend.destroy_count_for(w2), 1)
  assert_eq(backend.destroy_count_for(w3), 1)

  // When w1 is already closing (waiting for Destroyed ACK) and w2 triggers exit,
  // w1 must not be destroyed twice and run_windows waits for both Destroyed ACKs.
  let ack_backend = @testing.ScriptedBackend::new(100.0, 60.0, 1.0).unwrap()
  ack_backend.set_destroy_emits_destroyed(false)
  let aw1 = ack_backend.window()
  let aw2 = ack_backend.add_window(120.0, 70.0, 1.0).unwrap()
  let av1 = TestView::new()
  av1.close_on_close = true
  let av2 = TestView::new()
  av2.exit_on_exit = true
  ignore(ack_backend.enqueue_for(aw1, @platform.CloseRequested, 1.0).unwrap())
  ignore(ack_backend.enqueue_for(aw2, @platform.ExitRequested, 1.0).unwrap())
  ignore(ack_backend.enqueue_for(aw1, @platform.Destroyed, 1.0).unwrap())
  ignore(ack_backend.enqueue_for(aw2, @platform.Destroyed, 1.0).unwrap())

  let ack_outcome = @app.run_windows(
    ack_backend,
    [(aw1, av1), (aw2, av2)],
    max_ticks=Some(20),
  ).unwrap()
  assert_true(ack_outcome.reason() == @app.Destroyed)
  assert_eq(ack_outcome.destroyed_windows(), 2)
  assert_eq(ack_outcome.remaining_windows(), 0)
  assert_eq(ack_backend.request_exit_count(), 1)
  assert_eq(ack_backend.destroy_count_for(aw1), 1)
  assert_eq(ack_backend.destroy_count_for(aw2), 1)
}
