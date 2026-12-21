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
