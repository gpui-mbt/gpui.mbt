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

  backend.set_metrics_for(win2, 400.0, 240.0, 2.0).unwrap()
  ignore(
    backend
    .enqueue_for(win2, @platform.Resized(width=400.0, height=240.0), 2.0)
    .unwrap(),
  )
  ignore(backend.enqueue_for(win1, @platform.CloseRequested, 1.0).unwrap())
  ignore(backend.enqueue_for(win2, @platform.CloseRequested, 2.0).unwrap())

  let outcome = @app.run_windows(
    backend,
    [(win1, view1), (win2, view2)],
    max_ticks=Some(30),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(outcome.destroyed_windows(), 2)
  assert_eq(outcome.remaining_windows(), 0)
  assert_eq(backend.present_count_for(win1), 1)
  assert_eq(backend.present_count_for(win2), 2)
  assert_eq(backend.destroy_count_for(win1), 1)
  assert_eq(backend.destroy_count_for(win2), 1)
  let snap1 = backend.last_present_for(win1).unwrap()
  let snap2 = backend.last_present_for(win2).unwrap()
  assert_eq(snap1.viewport().size().width(), 120.0)
  assert_eq(snap1.scale(), 1.0)
  assert_eq(snap2.viewport().size().width(), 400.0)
  assert_eq(snap2.scale(), 2.0)
}

///|
test "run_windows broadcasts unmanaged ExitRequested and validates inputs" {
  let backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  let win1 = backend.window()
  let view1 = TestView::new()
  let empty_windows : Array[(@platform.WindowId, TestView)] = []
  assert_true(@app.run_windows(backend, empty_windows) is Err(_))
  assert_true(
    @app.run_windows(backend, [(win1, view1), (win1, view1)]) is Err(_),
  )

  let host_backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  let w1 = host_backend.window()
  let w2 = host_backend.add_window(200.0, 100.0, 1.0).unwrap()
  let host_control_win = host_backend.add_window(10.0, 10.0, 1.0).unwrap()
  let v1 = TestView::new()
  v1.exit_on_exit = true
  let v2 = TestView::new()
  v2.exit_on_exit = true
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
test "run_windows honors MaxTicks and rejects regressing sequences per window" {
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
