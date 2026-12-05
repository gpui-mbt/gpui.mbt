///|
/// Renderer recovery lifecycle state matching `docs/platform.md`.
#derive(Eq)
pub(all) enum RendererState {
  Ready
  Recovering
  Unavailable
}

///|
pub extend RendererState with Eq::{not_equal, equal}

///|
/// Bounded backoff schedule and deadline for renderer-loss recovery.
pub struct RecoveryConfig {
  priv backoff_ms : Array[UInt64]
  priv deadline_ms : UInt64
}

///|
/// Standard policy: at most 3 attempts at 0 ms, 50 ms, and 250 ms within 1,000 ms.
pub fn RecoveryConfig::standard() -> RecoveryConfig {
  { backoff_ms: [0UL, 50UL, 250UL], deadline_ms: 1000UL, }
}

///|
pub fn RecoveryConfig::new(
  backoff_ms : Array[UInt64],
  deadline_ms : UInt64,
) -> Result[RecoveryConfig, @diagnostics.FrameworkError] {
  if backoff_ms.length() == 0 || backoff_ms.length() > 16 {
    return Err(
      app_error(
        "recovery_config", "backoff_ms must contain between 1 and 16 entries",
      ),
    )
  }
  let copied : Array[UInt64] = []
  for delay in backoff_ms {
    copied.push(delay)
  }
  Ok({ backoff_ms: copied, deadline_ms, })
}

///|
pub fn RecoveryConfig::backoff_ms(self : RecoveryConfig) -> Array[UInt64] {
  let copied : Array[UInt64] = []
  for delay in self.backoff_ms {
    copied.push(delay)
  }
  copied
}

///|
pub fn RecoveryConfig::deadline_ms(self : RecoveryConfig) -> UInt64 {
  self.deadline_ms
}

///|
/// Actionable next step produced by `RendererRecovery`.
pub(all) enum RecoveryStep {
  WaitMs(UInt64)
  Attempt(Int32)
  Exhausted(@diagnostics.FrameworkError)
  AlreadyUnavailable
}

///|
/// Coalesces duplicate surface/device losses into one bounded recovery episode.
pub struct RendererRecovery {
  priv config : RecoveryConfig
  priv mut state : RendererState
  priv mut attempts : Int32
  priv mut episode_start_ms : UInt64
  priv mut last_error : @diagnostics.FrameworkError?
}

///|
pub fn RendererRecovery::new(
  config~ : RecoveryConfig = RecoveryConfig::standard(),
) -> RendererRecovery {
  {
    config,
    state: Ready,
    attempts: 0,
    episode_start_ms: 0UL,
    last_error: None,
  }
}

///|
pub fn RendererRecovery::state(self : RendererRecovery) -> RendererState {
  self.state
}

///|
pub fn RendererRecovery::attempts(self : RendererRecovery) -> Int32 {
  self.attempts
}

///|
pub fn RendererRecovery::last_error(
  self : RendererRecovery,
) -> @diagnostics.FrameworkError? {
  self.last_error
}

///|
pub fn RendererRecovery::is_recoverable_error(
  error : @diagnostics.FrameworkError,
) -> Bool {
  error.code() is @diagnostics.SurfaceLost ||
  error.code() is @diagnostics.DeviceLost
}

///|
/// Enter `Recovering` from `Ready`. Duplicate loss signals while already
/// `Recovering` or `Unavailable` coalesce into the existing state and return
/// `false` so no busy-loop or counter reset occurs.
pub fn RendererRecovery::on_loss(
  self : RendererRecovery,
  now_ms : UInt64,
  error : @diagnostics.FrameworkError,
) -> Bool {
  if self.state is Ready {
    self.state = Recovering
    self.attempts = 0
    self.episode_start_ms = now_ms
    self.last_error = Some(error)
    true
  } else {
    false
  }
}

///|
/// Start a fresh recovery episode explicitly (for example after `Unavailable`).
pub fn RendererRecovery::begin_explicit_recovery(
  self : RendererRecovery,
  now_ms : UInt64,
) -> Unit {
  self.state = Recovering
  self.attempts = 0
  self.episode_start_ms = now_ms
}

///|
/// Inspect the next recovery step for `now_ms` without mutating state.
pub fn RendererRecovery::peek_step(
  self : RendererRecovery,
  now_ms : UInt64,
) -> RecoveryStep {
  match self.state {
    Unavailable | Ready => AlreadyUnavailable
    Recovering => {
      let elapsed = if now_ms >= self.episode_start_ms {
        now_ms - self.episode_start_ms
      } else {
        0UL
      }
      if self.attempts >= self.config.backoff_ms.length() ||
        elapsed > self.config.deadline_ms {
        let err = match self.last_error {
          Some(value) => value
          None =>
            @diagnostics.FrameworkError::new(
              @diagnostics.DeviceLost,
              "renderer_recovery",
              subsystem="app",
              backend="window-runtime",
              message="renderer recovery exhausted",
            )
        }
        Exhausted(err)
      } else {
        let delay = self.config.backoff_ms[self.attempts]
        if elapsed < delay {
          WaitMs(delay - elapsed)
        } else {
          Attempt(self.attempts + 1)
        }
      }
    }
  }
}

///|
/// Compute the next recovery step for `now_ms`. Transitions to `Unavailable`
/// once attempts or deadline are exhausted, emitting `Exhausted` once.
pub fn RendererRecovery::next_step(
  self : RendererRecovery,
  now_ms : UInt64,
) -> RecoveryStep {
  let step = self.peek_step(now_ms)
  if step is Exhausted(_) {
    self.state = Unavailable
  }
  step
}

///|
pub fn RendererRecovery::record_success(self : RendererRecovery) -> Unit {
  self.state = Ready
  self.attempts = 0
  self.episode_start_ms = 0UL
  self.last_error = None
}

///|
pub fn RendererRecovery::record_failure(
  self : RendererRecovery,
  now_ms : UInt64,
  error : @diagnostics.FrameworkError,
) -> RecoveryStep {
  self.attempts += 1
  self.last_error = Some(error)
  self.next_step(now_ms)
}

///|
fn[B : @platform.Backend] apply_recovery_outcome(
  backend : B,
  window : @platform.WindowId,
  outcome : EventOutcome,
  closing : Ref[Bool],
  dirty : Ref[Bool],
) -> Result[Unit, @diagnostics.FrameworkError] {
  if outcome.exit {
    match app_stop_window(backend, window, true) {
      Err(error) => return Err(error)
      Ok(_) => ()
    }
    closing.val = true
  } else if outcome.close {
    match app_stop_window(backend, window, false) {
      Err(error) => return Err(error)
      Ok(_) => ()
    }
    closing.val = true
  } else if outcome.repaint {
    dirty.val = true
  }
  Ok(())
}

///|
fn[B : @platform.Backend] notify_renderer_state(
  backend : B,
  window : @platform.WindowId,
  state : RendererState,
  error : @diagnostics.FrameworkError?,
  on_renderer_state : (RendererState, @diagnostics.FrameworkError?) -> Result[
    EventOutcome,
    @diagnostics.FrameworkError,
  ],
  closing : Ref[Bool],
  dirty : Ref[Bool],
) -> Result[Unit, @diagnostics.FrameworkError] {
  let outcome = match on_renderer_state(state, error) {
    Err(err) => return Err(err)
    Ok(value) => value
  }
  apply_recovery_outcome(backend, window, outcome, closing, dirty)
}

///|
fn clamp_recovery_wait_ms(timeout_ms : Int32, wait_ms : UInt64) -> Int32 {
  let cap = timeout_ms.to_uint64()
  if wait_ms <= cap {
    wait_ms.to_int()
  } else {
    timeout_ms
  }
}

///|
fn[B : @platform.Backend] handle_recovery_exhausted(
  backend : B,
  window : @platform.WindowId,
  exhausted_err : @diagnostics.FrameworkError,
  on_renderer_state : (RendererState, @diagnostics.FrameworkError?) -> Result[
    EventOutcome,
    @diagnostics.FrameworkError,
  ],
  closing : Ref[Bool],
  dirty : Ref[Bool],
) -> Result[Unit, @diagnostics.FrameworkError] {
  dirty.val = false
  notify_renderer_state(
    backend,
    window,
    Unavailable,
    Some(exhausted_err),
    on_renderer_state,
    closing,
    dirty,
  )
}

///|
/// Run one window with automatic bounded recovery when `present` fails with
/// `SurfaceLost` or `DeviceLost`. On exhaustion, transitions to `Unavailable`
/// and keeps the application alive so it can report failure and close cleanly.
pub fn[B : @platform.Backend, V : WindowView] run_window_with_recovery(
  backend : B,
  window : @platform.WindowId,
  view : V,
  recover : (@platform.WindowId) -> Result[Unit, @diagnostics.FrameworkError],
  now_ms : () -> UInt64,
  on_renderer_state~ : (RendererState, @diagnostics.FrameworkError?) -> Result[
    EventOutcome,
    @diagnostics.FrameworkError,
  ] = fn(_, _) { Ok(EventOutcome::none()) },
  config~ : RecoveryConfig = RecoveryConfig::standard(),
  timeout_ms~ : Int32 = 16,
  max_ticks~ : Int32? = None,
  present_on_start~ : Bool = true,
) -> Result[WindowRunOutcome, @diagnostics.FrameworkError] {
  if timeout_ms < 0 {
    return Err(app_error("window_runtime", "timeout must be non-negative"))
  }
  match max_ticks {
    Some(limit) if limit < 0 =>
      return Err(app_error("window_runtime", "max_ticks must be non-negative"))
    _ => ()
  }
  let mut metrics = match app_sample_metrics(backend, window) {
    Err(error) => return Err(error)
    Ok(value) => value
  }
  let recovery = RendererRecovery::new(config~)
  let dirty = Ref(present_on_start)
  let closing = Ref(false)
  let mut done = false
  let mut frames = 0
  let mut events = 0
  let mut last_sequence : Int64 = 0
  let mut ticks = 0
  while !done {
    if max_ticks is Some(limit) && ticks >= limit {
      return Ok({ reason: MaxTicks, frames, events, last_sequence, })
    }
    ticks += 1
    if !closing.val && recovery.state() is Recovering {
      match recovery.next_step(now_ms()) {
        Attempt(_) =>
          match recover(window) {
            Ok(_) => {
              recovery.record_success()
              dirty.val = true
              match
                notify_renderer_state(
                  backend,
                  window,
                  Ready,
                  None,
                  on_renderer_state,
                  closing,
                  dirty,
                ) {
                Err(error) => return Err(error)
                Ok(_) => ()
              }
            }
            Err(err) =>
              match recovery.record_failure(now_ms(), err) {
                Exhausted(exhausted_err) =>
                  match
                    handle_recovery_exhausted(
                      backend, window, exhausted_err, on_renderer_state, closing,
                      dirty,
                    ) {
                    Err(error) => return Err(error)
                    Ok(_) => ()
                  }
                _ => ()
              }
          }
        Exhausted(exhausted_err) =>
          match
            handle_recovery_exhausted(
              backend, window, exhausted_err, on_renderer_state, closing, dirty,
            ) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        WaitMs(_) | AlreadyUnavailable => ()
      }
    }
    if !closing.val && recovery.state() is Ready && dirty.val {
      metrics = match app_sample_metrics(backend, window) {
        Err(error) => return Err(error)
        Ok(value) => value
      }
      let snapshot = match view.scene(metrics) {
        Err(error) => return Err(error)
        Ok(value) => value
      }
      match app_validate_scene(snapshot, metrics) {
        Err(error) => return Err(error)
        Ok(_) => ()
      }
      match backend.present(window, snapshot) {
        Ok(_) => {
          frames += 1
          dirty.val = false
          let outcome = match view.after_present(metrics) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
          match
            apply_recovery_outcome(backend, window, outcome, closing, dirty) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        }
        Err(err) =>
          if RendererRecovery::is_recoverable_error(err) {
            if recovery.on_loss(now_ms(), err) {
              match
                notify_renderer_state(
                  backend,
                  window,
                  Recovering,
                  Some(err),
                  on_renderer_state,
                  closing,
                  dirty,
                ) {
                Err(error) => return Err(error)
                Ok(_) => ()
              }
            }
          } else {
            return Err(err)
          }
      }
    } else if recovery.state() is Unavailable {
      dirty.val = false
    }
    let poll_timeout = if !closing.val && recovery.state() is Recovering {
      match recovery.peek_step(now_ms()) {
        Attempt(_) | Exhausted(_) => 0
        WaitMs(wait_ms) => clamp_recovery_wait_ms(timeout_ms, wait_ms)
        AlreadyUnavailable => timeout_ms
      }
    } else {
      timeout_ms
    }
    let event = match backend.next_event(timeout_ms=poll_timeout) {
      Err(error) => return Err(error)
      Ok(None) => {
        if !closing.val {
          let outcome = match view.on_idle(metrics) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
          match
            apply_recovery_outcome(backend, window, outcome, closing, dirty) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        }
        continue
      }
      Ok(Some(value)) => value
    }
    if event.window() == window {
      if event.sequence() <= last_sequence {
        return Err(
          app_error("window_event_sequence", "event sequence did not increase"),
        )
      }
      last_sequence = event.sequence()
      if event.kind() is @platform.Destroyed {
        done = true
      } else if !closing.val {
        events += 1
        let kind = event.kind()
        if kind is @platform.Resized(width=_, height=_) ||
          kind is @platform.ScaleChanged {
          metrics = match app_sample_metrics(backend, window) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
        }
        let outcome = match view.handle_event(event, metrics) {
          Err(error) => return Err(error)
          Ok(value) => value
        }
        match apply_recovery_outcome(backend, window, outcome, closing, dirty) {
          Err(error) => return Err(error)
          Ok(_) => ()
        }
      }
    } else if event.kind() is @platform.ExitRequested && !closing.val {
      events += 1
      let outcome = match view.handle_event(event, metrics) {
        Err(error) => return Err(error)
        Ok(value) => value
      }
      match apply_recovery_outcome(backend, window, outcome, closing, dirty) {
        Err(error) => return Err(error)
        Ok(_) => ()
      }
    }
  }
  Ok({ reason: Destroyed, frames, events, last_sequence, })
}
