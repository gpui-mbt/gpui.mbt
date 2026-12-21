///|
fn recovery_test_error(
  code : @diagnostics.ErrorCode,
  operation : String,
) -> @diagnostics.FrameworkError {
  @diagnostics.FrameworkError::new(
    code,
    operation,
    subsystem="app-test",
    backend="scripted-backend",
  )
}

///|
test "renderer recovery coalesces duplicate losses and respects bounded backoff" {
  let recovery = @app.RendererRecovery::new()
  assert_true(recovery.state() == @app.Ready)
  let err1 = recovery_test_error(@diagnostics.SurfaceLost, "present")
  let err2 = recovery_test_error(@diagnostics.DeviceLost, "present")
  assert_true(@app.RendererRecovery::is_recoverable_error(err1))
  assert_true(@app.RendererRecovery::is_recoverable_error(err2))
  assert_false(
    @app.RendererRecovery::is_recoverable_error(
      recovery_test_error(@diagnostics.Busy, "present"),
    ),
  )
  assert_false(
    @app.RendererRecovery::is_recoverable_error(
      recovery_test_error(@diagnostics.InvalidInput, "present"),
    ),
  )

  assert_true(recovery.on_loss(100UL, err1))
  assert_true(recovery.state() == @app.Recovering)
  // Duplicate losses coalesce into the active episode.
  assert_false(recovery.on_loss(110UL, err2))

  // Attempt 1 at +0ms
  assert_true(recovery.next_step(100UL) is @app.Attempt(1))
  assert_true(recovery.record_failure(100UL, err1) is @app.WaitMs(50UL))
  assert_true(recovery.next_step(130UL) is @app.WaitMs(20UL))

  // Attempt 2 at +50ms
  assert_true(recovery.next_step(150UL) is @app.Attempt(2))
  assert_true(recovery.record_failure(150UL, err2) is @app.WaitMs(200UL))

  // Attempt 3 at +250ms -> exhaustion transitions to Unavailable
  assert_true(recovery.next_step(350UL) is @app.Attempt(3))
  assert_true(recovery.record_failure(350UL, err2) is @app.Exhausted(_))
  assert_true(recovery.state() == @app.Unavailable)
  assert_true(recovery.next_step(400UL) is @app.AlreadyUnavailable)
  assert_eq(recovery.attempts(), 3)

  // Explicit recovery starts a fresh episode and success restores Ready.
  recovery.begin_explicit_recovery(500UL)
  assert_true(recovery.state() == @app.Recovering)
  assert_true(recovery.next_step(500UL) is @app.Attempt(1))
  recovery.record_success()
  assert_true(recovery.state() == @app.Ready)
  assert_true(recovery.last_error() is None)
}

///|
test "renderer recovery enforces deadline even before 3 attempts" {
  let recovery = @app.RendererRecovery::new()
  let err = recovery_test_error(@diagnostics.DeviceLost, "present")
  assert_true(recovery.on_loss(1000UL, err))
  assert_true(recovery.next_step(2001UL) is @app.Exhausted(_))
  assert_true(recovery.state() == @app.Unavailable)
  assert_true(@app.RecoveryConfig::new([], 1000UL) is Err(_))
}

///|
test "run_window_with_recovery distinguishes Busy from SurfaceLost and recovers cleanly" {
  let backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  backend.fail_next_present(recovery_test_error(@diagnostics.Busy, "present"))
  backend.fail_next_present(
    recovery_test_error(@diagnostics.SurfaceLost, "present"),
  )
  ignore(backend.enqueue(@platform.FrameCompleted, 1.0).unwrap())
  let view = TestView::new()
  view.close_on_close = true
  let states : Array[@app.RendererState] = []
  let recover_calls = Ref(0)
  let now = Ref(0UL)
  let outcome = @app.run_window_with_recovery(
    backend,
    backend.window(),
    view,
    fn(_window) {
      recover_calls.val += 1
      Ok(())
    },
    fn() {
      now.val += 10UL
      now.val
    },
    on_renderer_state=fn(state, _err) {
      states.push(state)
      if state == @app.Ready {
        ignore(backend.enqueue(@platform.CloseRequested, 1.0).unwrap())
      }
      Ok(@app.EventOutcome::none())
    },
    max_ticks=Some(30),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  // Busy did NOT trigger recovery; only SurfaceLost did.
  assert_eq(recover_calls.val, 1)
  assert_eq(outcome.frames(), 1)
  assert_eq(backend.present_count(), 1)
  assert_eq(states.length(), 2)
  assert_true(states[0] == @app.Recovering)
  assert_true(states[1] == @app.Ready)
}

///|
test "run_window_with_recovery never revives a window that starts closing during recovery" {
  let backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  backend.fail_next_present(
    recovery_test_error(@diagnostics.SurfaceLost, "present"),
  )
  let view = TestView::new()
  view.close_on_close = true
  let recover_calls = Ref(0)
  let now = Ref(0UL)
  let config = @app.RecoveryConfig::new([50UL, 250UL], 1000UL).unwrap()
  let outcome = @app.run_window_with_recovery(
    backend,
    backend.window(),
    view,
    fn(_window) {
      recover_calls.val += 1
      Ok(())
    },
    fn() {
      now.val += 10UL
      now.val
    },
    on_renderer_state=fn(state, _err) {
      if state == @app.Recovering {
        Ok(@app.EventOutcome::close())
      } else {
        Ok(@app.EventOutcome::none())
      }
    },
    config~,
    max_ticks=Some(20),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(recover_calls.val, 0)
  assert_eq(outcome.frames(), 0)
  assert_eq(backend.destroy_count(), 1)
}

///|
test "run_window_with_recovery stays alive on Unavailable and exits on close" {
  let backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  backend.fail_next_present(
    recovery_test_error(@diagnostics.DeviceLost, "present"),
  )
  let view = TestView::new()
  view.close_on_close = true
  let states : Array[@app.RendererState] = []
  let recover_calls = Ref(0)
  let now = Ref(0UL)
  let config = @app.RecoveryConfig::new([0UL, 10UL], 500UL).unwrap()
  let outcome = @app.run_window_with_recovery(
    backend,
    backend.window(),
    view,
    fn(_window) {
      recover_calls.val += 1
      Err(recovery_test_error(@diagnostics.DeviceLost, "recover"))
    },
    fn() {
      now.val += 20UL
      now.val
    },
    on_renderer_state=fn(state, _err) {
      states.push(state)
      if state == @app.Unavailable {
        // Prove the window remains responsive to events after Unavailable.
        ignore(backend.enqueue(@platform.Wake, 1.0).unwrap())
        ignore(backend.enqueue(@platform.CloseRequested, 1.0).unwrap())
      }
      Ok(@app.EventOutcome::none())
    },
    config~,
    max_ticks=Some(30),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(recover_calls.val, 2)
  assert_eq(outcome.frames(), 0)
  assert_eq(outcome.events(), 2)
  assert_eq(states.length(), 2)
  assert_true(states[0] == @app.Recovering)
  assert_true(states[1] == @app.Unavailable)
}

///|
test "run_window_with_recovery propagates non-recoverable present failures" {
  let backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  backend.fail_next_present(
    recovery_test_error(@diagnostics.InvalidInput, "present"),
  )
  let view = TestView::new()
  let result = @app.run_window_with_recovery(
    backend,
    backend.window(),
    view,
    fn(_) { Ok(()) },
    fn() { 0UL },
    max_ticks=Some(5),
  )
  assert_true(result is Err(_))
}

///|
test "peek_step is side-effect-free and poll_timeout expiry still delivers Unavailable" {
  let recovery = @app.RendererRecovery::new()
  let err = recovery_test_error(@diagnostics.SurfaceLost, "present")
  assert_true(recovery.on_loss(100UL, err))
  assert_true(recovery.peek_step(2000UL) is @app.Exhausted(_))
  assert_true(recovery.state() == @app.Recovering)
  assert_true(recovery.peek_step(2000UL) is @app.Exhausted(_))
  assert_true(recovery.state() == @app.Recovering)
  assert_true(recovery.next_step(2000UL) is @app.Exhausted(_))
  assert_true(recovery.state() == @app.Unavailable)
  assert_true(recovery.peek_step(2000UL) is @app.AlreadyUnavailable)

  let backend = @testing.ScriptedBackend::new(100.0, 50.0, 1.0).unwrap()
  backend.fail_next_present(err)
  let view = TestView::new()
  view.close_on_close = true
  let states : Array[@app.RendererState] = []
  let state_errors : Array[@diagnostics.FrameworkError?] = []
  let recover_calls = Ref(0)
  let clocks : Array[UInt64] = [0UL, 0UL, 60UL, 70UL, 150UL, 150UL]
  let clock_idx = Ref(0)
  let config = @app.RecoveryConfig::new([50UL, 200UL], 100UL).unwrap()
  let outcome = @app.run_window_with_recovery(
    backend,
    backend.window(),
    view,
    fn(_window) {
      recover_calls.val += 1
      Err(recovery_test_error(@diagnostics.SurfaceLost, "recover"))
    },
    fn() {
      let i = clock_idx.val
      clock_idx.val += 1
      if i < clocks.length() {
        clocks[i]
      } else {
        150UL
      }
    },
    on_renderer_state=fn(state, state_err) {
      states.push(state)
      state_errors.push(state_err)
      if state == @app.Unavailable {
        ignore(backend.enqueue(@platform.CloseRequested, 1.0).unwrap())
      }
      Ok(@app.EventOutcome::none())
    },
    config~,
    max_ticks=Some(20),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(recover_calls.val, 1)
  assert_eq(states.length(), 2)
  assert_true(states[0] == @app.Recovering)
  assert_true(states[1] == @app.Unavailable)
  match state_errors[1] {
    Some(delivered) => assert_true(delivered.code() is @diagnostics.SurfaceLost)
    None => fail("expected error payload with Unavailable notification")
  }
}

///|
test "run_windows preserves fail-fast error contract on SurfaceLost while run_windows_with_recovery isolates Window A from Window B" {
  // Backward compatibility: existing run_windows still returns Err on SurfaceLost.
  let strict_backend = @testing.ScriptedBackend::new(120.0, 80.0, 1.0).unwrap()
  let sw1 = strict_backend.window()
  let sw2 = strict_backend.add_window(200.0, 120.0, 1.0).unwrap()
  strict_backend
  .fail_next_present_for(
    sw1,
    recovery_test_error(@diagnostics.SurfaceLost, "present"),
  )
  .unwrap()
  assert_true(
    @app.run_windows(
      strict_backend,
      [(sw1, TestView::new()), (sw2, TestView::new())],
      max_ticks=Some(10),
    )
    is Err(_),
  )

  // Opt-in run_windows_with_recovery: Window A SurfaceLost does not block Window B input or rendering.
  let backend = @testing.ScriptedBackend::new(120.0, 80.0, 1.0).unwrap()
  let win_a = backend.window()
  let win_b = backend.add_window(240.0, 160.0, 2.0).unwrap()
  backend
  .fail_next_present_for(
    win_a,
    recovery_test_error(@diagnostics.SurfaceLost, "present"),
  )
  .unwrap()
  let view_a = KeyCaptureView::new()
  view_a.repaint_on_event = true
  let view_b = KeyCaptureView::new()
  view_b.repaint_on_event = true
  let key_b = @primitives.KeyPressed(
    key=@primitives.Character("b"),
    modifiers=@primitives.Modifiers::none(),
    repeat=false,
  )
  // Window B receives input while Window A is waiting in SurfaceLost backoff.
  ignore(backend.enqueue_for(win_b, @platform.Input(key_b), 2.0).unwrap())
  ignore(backend.enqueue_for(win_b, @platform.Input(key_b), 2.0).unwrap())

  let now = Ref(0UL)
  let recovered_windows : Array[@platform.WindowId] = []
  let b_inputs_during_a_recovery = Ref(0)
  let b_presents_during_a_recovery = Ref(0)
  let config = @app.RecoveryConfig::new([25UL, 100UL], 500UL).unwrap()
  let outcome = @app.run_windows_with_recovery(
    backend,
    [(win_a, view_a), (win_b, view_b)],
    fn(scope) {
      match scope {
        @app.Surface(id) => {
          b_inputs_during_a_recovery.val = view_b.chars.length()
          b_presents_during_a_recovery.val = backend.present_count_for(win_b)
          recovered_windows.push(id)
          Ok(())
        }
        @app.SharedDevice(_) =>
          Err(
            recovery_test_error(@diagnostics.InvalidInput, "unexpected_scope"),
          )
      }
    },
    fn() {
      now.val += 10UL
      now.val
    },
    on_renderer_state=fn(scope, state, _err) {
      match (scope, state) {
        (@app.Surface(id), @app.Ready) if id == win_a => {
          ignore(
            backend.enqueue_for(win_a, @platform.CloseRequested, 1.0).unwrap(),
          )
          ignore(
            backend.enqueue_for(win_b, @platform.CloseRequested, 2.0).unwrap(),
          )
        }
        _ => ()
      }
      Ok(@app.EventOutcome::none())
    },
    config~,
    max_ticks=Some(40),
  ).unwrap()
  assert_true(outcome.reason() == @app.Destroyed)
  assert_eq(recovered_windows.length(), 1)
  assert_true(recovered_windows[0] == win_a)
  // During Window A recovery, Window B received >= 1 input AND >= 1 present.
  assert_true(b_inputs_during_a_recovery.val >= 1)
  assert_true(b_presents_during_a_recovery.val >= 1)
  assert_eq(view_b.chars, ["b", "b"])
  assert_eq(backend.present_count_for(win_a), 1)
  assert_true(backend.present_count_for(win_b) >= 3)
}

///|
test "MultiWindowRecoveryRuntime handles SharedDevice DeviceLost, image re-upload, exhaustion, explicit restart, and zero recreate after Window A close" {
  let backend = @testing.ScriptedBackend::new(100.0, 60.0, 1.0).unwrap()
  let win_a = backend.window()
  let win_b = backend.add_window(200.0, 120.0, 2.0).unwrap()
  let view_a = TestView::new()
  view_a.close_on_close = true
  let view_b = TestView::new()
  view_b.close_on_close = true
  let config = @app.RecoveryConfig::new([0UL, 10UL], 500UL).unwrap()
  let runtime = @app.MultiWindowRecoveryRuntime::new(
    backend,
    [(win_a, view_a), (win_b, view_b)],
    config~,
  ).unwrap()

  // Trigger DeviceLost on win_a; both live windows enter shared device recovery.
  backend
  .fail_next_present_for(
    win_a,
    recovery_test_error(@diagnostics.DeviceLost, "present"),
  )
  .unwrap()

  let now = Ref(0UL)
  let clock = fn() {
    now.val += 20UL
    now.val
  }
  let device_recover_attempts = Ref(0)
  let reuploaded_images = Ref(0)
  let recreate_win_a_after_close = Ref(0)
  let win_a_closed = Ref(false)
  let allow_recover = Ref(false)
  let last_recovered_ids : Array[@platform.WindowId] = []
  let device_states : Array[@app.RendererState] = []

  let recover_cb = fn(scope : @app.RecoveryScope) {
    match scope {
      @app.SharedDevice(ids) => {
        device_recover_attempts.val += 1
        last_recovered_ids.clear()
        for id in ids {
          last_recovered_ids.push(id)
          if win_a_closed.val && id == win_a {
            recreate_win_a_after_close.val += 1
          }
        }
        if allow_recover.val {
          reuploaded_images.val += ids.length()
          Ok(())
        } else {
          Err(recovery_test_error(@diagnostics.DeviceLost, "recreate_device"))
        }
      }
      @app.Surface(_) =>
        Err(recovery_test_error(@diagnostics.InvalidInput, "unexpected_scope"))
    }
  }
  let state_cb = fn(
    scope : @app.RecoveryScope,
    state : @app.RendererState,
    _err : @diagnostics.FrameworkError?,
  ) {
    if scope is @app.SharedDevice(_) {
      device_states.push(state)
    }
    Ok(@app.EventOutcome::none())
  }

  // Pump non-blockingly (timeout_ms=0) until attempts exhaust to Unavailable.
  for _i = 0; _i < 6; _i = _i + 1 {
    let step = runtime
      .step(
        backend,
        recover_cb,
        clock,
        on_renderer_state=state_cb,
        timeout_ms=0,
      )
      .unwrap()
    assert_true(step is @app.Running)
  }
  assert_true(runtime.device_state() == @app.Unavailable)
  assert_true(runtime.window_state(win_a) == Some(@app.Unavailable))
  assert_true(runtime.window_state(win_b) == Some(@app.Unavailable))
  assert_eq(device_recover_attempts.val, 2)
  assert_eq(runtime.device_attempts(), 2)
  assert_eq(device_states.length(), 2)
  assert_true(device_states[0] == @app.Recovering)
  assert_true(device_states[1] == @app.Unavailable)
  assert_eq(last_recovered_ids.length(), 2)
  assert_true(last_recovered_ids[0] == win_a)
  assert_true(last_recovered_ids[1] == win_b)

  // Close win_a while Unavailable; explicit restart must ONLY recover live win_b (0 recreates for win_a).
  win_a_closed.val = true
  ignore(backend.enqueue_for(win_a, @platform.CloseRequested, 1.0).unwrap())
  ignore(
    runtime
    .step(backend, recover_cb, clock, on_renderer_state=state_cb, timeout_ms=0)
    .unwrap(),
  )
  ignore(
    runtime
    .step(backend, recover_cb, clock, on_renderer_state=state_cb, timeout_ms=0)
    .unwrap(),
  )
  assert_false(runtime.restart_surface_recovery(win_a, now.val))

  // Explicitly restart shared device recovery with allow_recover=true.
  allow_recover.val = true
  assert_true(runtime.restart_device_recovery(now.val))
  ignore(
    runtime
    .step(backend, recover_cb, clock, on_renderer_state=state_cb, timeout_ms=0)
    .unwrap(),
  )
  assert_true(runtime.device_state() == @app.Ready)
  assert_eq(recreate_win_a_after_close.val, 0)
  assert_eq(last_recovered_ids.length(), 1)
  assert_true(last_recovered_ids[0] == win_b)
  assert_eq(reuploaded_images.val, 1)
  assert_eq(backend.present_count_for(win_a), 0)
  assert_eq(backend.present_count_for(win_b), 1)

  // Close win_b to finish cleanly; restart_device_recovery must now return false.
  ignore(backend.enqueue_for(win_b, @platform.CloseRequested, 2.0).unwrap())
  let mut finished = false
  for _i = 0; _i < 5; _i = _i + 1 {
    match
      runtime
      .step(
        backend,
        recover_cb,
        clock,
        on_renderer_state=state_cb,
        timeout_ms=0,
      )
      .unwrap() {
      @app.Completed(outcome) => {
        assert_true(outcome.reason() == @app.Destroyed)
        assert_eq(outcome.destroyed_windows(), 2)
        finished = true
        break
      }
      @app.Running => ()
    }
  }
  assert_true(finished)
  assert_false(runtime.restart_device_recovery(now.val))
}

///|
test "MultiWindowRecoveryRuntime does not count Busy as failure and does not spin without FrameScheduling" {
  let backend = @testing.ScriptedBackend::new(160.0, 90.0, 1.0).unwrap()
  backend.set_frame_scheduling_supported(false)
  let win_a = backend.window()
  let win_b = backend.add_window(200.0, 100.0, 1.0).unwrap()
  backend
  .fail_next_present_for(
    win_a,
    recovery_test_error(@diagnostics.Busy, "present"),
  )
  .unwrap()
  backend
  .fail_next_present_for(
    win_a,
    recovery_test_error(@diagnostics.Busy, "present"),
  )
  .unwrap()
  let view_a = TestView::new()
  view_a.close_on_close = true
  let view_b = TestView::new()
  view_b.close_on_close = true
  let runtime = @app.MultiWindowRecoveryRuntime::new(backend, [
    (win_a, view_a),
    (win_b, view_b),
  ]).unwrap()
  let recover_calls = Ref(0)
  let recover_cb = fn(_scope : @app.RecoveryScope) {
    recover_calls.val += 1
    Ok(())
  }

  for _i = 0; _i < 4; _i = _i + 1 {
    let step = runtime
      .step(backend, recover_cb, fn() { 0UL }, timeout_ms=0)
      .unwrap()
    assert_true(step is @app.Running)
  }
  assert_eq(recover_calls.val, 0)
  assert_eq(runtime.device_attempts(), 0)
  assert_eq(runtime.surface_attempts(win_a), Some(0))
  assert_eq(runtime.surface_attempts(win_b), Some(0))
  assert_eq(backend.present_count_for(win_a), 1)
  assert_eq(backend.present_count_for(win_b), 1)
  assert_eq(runtime.ticks(), 4)
}

///|
test "MultiWindowRecoveryRuntime external step(timeout_ms=0) mixes Busy, SurfaceLost, DeviceLost, close-during-recovery, deadline expiry, and delayed FrameCompleted" {
  let backend = @testing.ScriptedBackend::new(120.0, 80.0, 1.0).unwrap()
  let win_a = backend.window()
  let win_b = backend.add_window(240.0, 160.0, 2.0).unwrap()
  let view_a = KeyCaptureView::new()
  view_a.repaint_on_event = true
  let view_b = KeyCaptureView::new()
  view_b.repaint_on_event = true
  let config = @app.RecoveryConfig::new([50UL, 100UL], 120UL).unwrap()
  let runtime = @app.MultiWindowRecoveryRuntime::new(
    backend,
    [(win_a, view_a), (win_b, view_b)],
    config~,
  ).unwrap()

  // Window A hits Busy (non-fatal backpressure), then SurfaceLost.
  backend
  .fail_next_present_for(
    win_a,
    recovery_test_error(@diagnostics.Busy, "present"),
  )
  .unwrap()
  backend
  .fail_next_present_for(
    win_a,
    recovery_test_error(@diagnostics.SurfaceLost, "present"),
  )
  .unwrap()
  ignore(backend.enqueue_for(win_a, @platform.FrameCompleted, 1.0).unwrap())
  let key_b = @primitives.KeyPressed(
    key=@primitives.Character("q"),
    modifiers=@primitives.Modifiers::none(),
    repeat=false,
  )
  ignore(backend.enqueue_for(win_b, @platform.Input(key_b), 2.0).unwrap())

  let now = Ref(0UL)
  let clock = fn() { now.val }
  let surface_recover_calls = Ref(0)
  let device_recover_calls = Ref(0)
  let reuploaded_images = Ref(0)
  let win_a_closed = Ref(false)
  let recreate_win_a_after_close = Ref(0)
  let allow_device_recover = Ref(false)
  let recover_cb = fn(scope : @app.RecoveryScope) {
    match scope {
      @app.Surface(id) => {
        surface_recover_calls.val += 1
        if win_a_closed.val && id == win_a {
          recreate_win_a_after_close.val += 1
        }
        Ok(())
      }
      @app.SharedDevice(ids) => {
        device_recover_calls.val += 1
        for id in ids {
          if win_a_closed.val && id == win_a {
            recreate_win_a_after_close.val += 1
          }
        }
        if allow_device_recover.val {
          reuploaded_images.val += ids.length()
          Ok(())
        } else {
          Err(recovery_test_error(@diagnostics.DeviceLost, "recreate_device"))
        }
      }
    }
  }

  // Tick 1: Window A gets Busy (not counted as recovery failure), Window B presents.
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_eq(surface_recover_calls.val, 0)
  assert_eq(runtime.surface_attempts(win_a), Some(0))
  assert_eq(backend.present_count_for(win_b), 1)

  // Tick 2: Window A enters SurfaceLost backoff (50ms); Window B handles input and repaints.
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_true(runtime.window_state(win_a) == Some(@app.Recovering))
  assert_true(runtime.window_state(win_b) == Some(@app.Ready))
  assert_eq(view_b.chars, ["q"])

  // Tick 3: Still inside backoff window (now=20 < 50): 0 wasted retry attempts, Window B still presents.
  now.val = 20UL
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_eq(surface_recover_calls.val, 0)
  assert_true(backend.present_count_for(win_b) >= 2)

  // Tick 4: Backoff elapsed (now=60 >= 50): Window A recovers surface and presents.
  now.val = 60UL
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_eq(surface_recover_calls.val, 1)
  assert_true(runtime.window_state(win_a) == Some(@app.Ready))
  assert_eq(backend.present_count_for(win_a), 1)

  // Trigger DeviceLost on Window B; close Window A while SharedDevice is Recovering.
  backend
  .fail_next_present_for(
    win_b,
    recovery_test_error(@diagnostics.DeviceLost, "present"),
  )
  .unwrap()
  ignore(backend.enqueue_for(win_b, @platform.Input(key_b), 2.0).unwrap())
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_true(runtime.device_state() == @app.Recovering)

  win_a_closed.val = true
  ignore(backend.enqueue_for(win_a, @platform.CloseRequested, 1.0).unwrap())
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )

  // Advance past deadline (60 + 120 = 180) so SharedDevice expires to Unavailable.
  now.val = 200UL
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_true(runtime.device_state() == @app.Unavailable)
  assert_eq(recreate_win_a_after_close.val, 0)

  // Explicit restart recovers only live Window B (with image re-upload); delayed FrameCompleted is harmless.
  allow_device_recover.val = true
  assert_true(runtime.restart_device_recovery(now.val))
  now.val = 260UL
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_true(runtime.device_state() == @app.Ready)
  assert_eq(reuploaded_images.val, 1)
  assert_eq(recreate_win_a_after_close.val, 0)

  ignore(backend.enqueue_for(win_b, @platform.FrameCompleted, 2.0).unwrap())
  assert_true(
    runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
    is @app.Running,
  )
  assert_true(runtime.device_state() == @app.Ready)
  assert_eq(recreate_win_a_after_close.val, 0)

  // Close Window B to finish cleanly.
  ignore(backend.enqueue_for(win_b, @platform.CloseRequested, 2.0).unwrap())
  let mut completed = false
  for _i = 0; _i < 4; _i = _i + 1 {
    if runtime.step(backend, recover_cb, clock, timeout_ms=0).unwrap()
      is @app.Completed(_) {
      completed = true
      break
    }
  }
  assert_true(completed)
}
