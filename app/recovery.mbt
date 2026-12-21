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
/// Returns `true` only for recoverable GPU surface/device losses.
/// `Busy` is frame-in-flight backpressure, not a loss, and returns `false`.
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
fn[B : @platform.Backend, V] notify_renderer_state(
  backend : B,
  state : ManagedWindow[V],
  renderer_state : RendererState,
  error : @diagnostics.FrameworkError?,
  on_renderer_state : (RendererState, @diagnostics.FrameworkError?) -> Result[
    EventOutcome,
    @diagnostics.FrameworkError,
  ],
) -> Result[Unit, @diagnostics.FrameworkError] {
  let outcome = match on_renderer_state(renderer_state, error) {
    Err(err) => return Err(err)
    Ok(value) => value
  }
  app_apply_single_outcome(backend, state, outcome)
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
fn[B : @platform.Backend, V] handle_recovery_exhausted(
  backend : B,
  state : ManagedWindow[V],
  exhausted_err : @diagnostics.FrameworkError,
  on_renderer_state : (RendererState, @diagnostics.FrameworkError?) -> Result[
    EventOutcome,
    @diagnostics.FrameworkError,
  ],
) -> Result[Unit, @diagnostics.FrameworkError] {
  state.dirty = false
  state.waiting_for_frame = false
  notify_renderer_state(
    backend,
    state,
    Unavailable,
    Some(exhausted_err),
    on_renderer_state,
  )
}

///|
/// Run one window with automatic bounded recovery when `present` fails with
/// `SurfaceLost` or `DeviceLost`. `Busy` is handled as normal frame-in-flight
/// backpressure (never treated as a loss). On exhaustion, transitions to
/// `Unavailable` and keeps the application alive so it can report failure and
/// close cleanly. Never revives a window once closing or destroyed.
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
  let initial = match app_sample_metrics(backend, window) {
    Err(error) => return Err(error)
    Ok(value) => value
  }
  let supports_frame_scheduling = app_supports_frame_scheduling(backend)
  let state = ManagedWindow::new(window, view, initial, present_on_start)
  let recovery = RendererRecovery::new(config~)
  let mut frames = 0
  let mut events = 0
  let mut ticks = 0
  while !state.destroyed {
    if max_ticks is Some(limit) && ticks >= limit {
      return Ok({
        reason: MaxTicks,
        frames,
        events,
        last_sequence: state.last_sequence,
      })
    }
    ticks += 1
    if !state.closing && recovery.state() is Recovering {
      match recovery.next_step(now_ms()) {
        Attempt(_) =>
          match recover(window) {
            Ok(_) => {
              recovery.record_success()
              state.waiting_for_frame = false
              state.dirty = true
              match
                notify_renderer_state(
                  backend,
                  state,
                  Ready,
                  None,
                  on_renderer_state,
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
                      backend, state, exhausted_err, on_renderer_state,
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
              backend, state, exhausted_err, on_renderer_state,
            ) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        WaitMs(_) | AlreadyUnavailable => ()
      }
    }
    if recovery.state() is Ready && state.can_present() {
      match app_try_present_window(backend, state) {
        Ok(Presented) => {
          frames += 1
          let outcome = match state.view.after_present(state.metrics) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
          match app_apply_single_outcome(backend, state, outcome) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        }
        Ok(DeferredBusy) => ()
        Err(err) =>
          if RendererRecovery::is_recoverable_error(err) {
            state.waiting_for_frame = false
            if recovery.on_loss(now_ms(), err) {
              match
                notify_renderer_state(
                  backend,
                  state,
                  Recovering,
                  Some(err),
                  on_renderer_state,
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
      state.dirty = false
      state.waiting_for_frame = false
    }
    let poll_timeout = if !state.closing && recovery.state() is Recovering {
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
        if !supports_frame_scheduling {
          state.waiting_for_frame = false
        }
        if !state.closing && !state.destroyed {
          let outcome = match state.view.on_idle(state.metrics) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
          match app_apply_single_outcome(backend, state, outcome) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        }
        continue
      }
      Ok(Some(value)) => value
    }
    if !supports_frame_scheduling {
      state.waiting_for_frame = false
    }
    if event.window() == window {
      if event.sequence() <= state.last_sequence {
        return Err(
          app_error("window_event_sequence", "event sequence did not increase"),
        )
      }
      state.last_sequence = event.sequence()
      if event.kind() is @platform.Destroyed {
        state.destroyed = true
      } else {
        if event.kind() is @platform.FrameCompleted {
          state.on_frame_completed()
        }
        if !state.closing {
          events += 1
          let kind = event.kind()
          if kind is @platform.Resized(width=_, height=_) ||
            kind is @platform.ScaleChanged {
            state.metrics = match app_sample_metrics(backend, window) {
              Err(error) => return Err(error)
              Ok(value) => value
            }
          }
          let outcome = match state.view.handle_event(event, state.metrics) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
          match app_apply_single_outcome(backend, state, outcome) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        }
      }
    } else if event.kind() is @platform.ExitRequested && !state.closing {
      events += 1
      let outcome = match state.view.handle_event(event, state.metrics) {
        Err(error) => return Err(error)
        Ok(value) => value
      }
      match app_apply_single_outcome(backend, state, outcome) {
        Err(error) => return Err(error)
        Ok(_) => ()
      }
    }
  }
  Ok({ reason: Destroyed, frames, events, last_sequence: state.last_sequence, })
}

///|
/// Identifies whether a renderer-loss episode affects one window's surface or
/// the shared GPU device backing all live windows on the backend.
pub(all) enum RecoveryScope {
  Surface(@platform.WindowId)
  SharedDevice(Array[@platform.WindowId])
}

///|
/// Step result returned by `MultiWindowRecoveryRuntime::step` for non-blocking
/// host event-loop integration (for example, polling with `timeout_ms=0`).
pub(all) enum PumpStep {
  Running
  Completed(MultiWindowOutcome)
}

///|
/// Non-blocking multi-window runtime with isolated per-window `SurfaceLost`
/// recovery and coordinated shared `DeviceLost` recovery. Existing
/// `run_windows` keeps its strict fail-fast contract; consumers that need
/// multi-window recovery or external event-loop pumping opt into this runtime.
pub struct MultiWindowRecoveryRuntime[V] {
  priv states : Array[ManagedWindow[V]]
  priv surface_recoveries : Array[RendererRecovery]
  priv device_recovery : RendererRecovery
  priv index_by_window : Map[Int64, Int32]
  priv supports_frame_scheduling : Bool
  priv exiting : Ref[Bool]
  priv mut total_frames : Int32
  priv mut total_events : Int32
  priv mut destroyed_windows : Int32
  priv mut ticks : Int32
}

///|
pub fn[B : @platform.Backend, V] MultiWindowRecoveryRuntime::new(
  backend : B,
  windows : Array[(@platform.WindowId, V)],
  config~ : RecoveryConfig = RecoveryConfig::standard(),
  present_on_start~ : Bool = true,
) -> Result[MultiWindowRecoveryRuntime[V], @diagnostics.FrameworkError] {
  if windows.length() == 0 {
    return Err(app_error("multi_window_runtime", "windows must not be empty"))
  }
  let supports_frame_scheduling = app_supports_frame_scheduling(backend)
  let states : Array[ManagedWindow[V]] = []
  let surface_recoveries : Array[RendererRecovery] = []
  let index_by_window : Map[Int64, Int32] = Map([])
  for index = 0; index < windows.length(); index = index + 1 {
    let (id, view) = windows[index]
    if index_by_window.contains(id.value()) {
      return Err(app_error("multi_window_runtime", "duplicate window id"))
    }
    let metrics = match app_sample_metrics(backend, id) {
      Err(error) => return Err(error)
      Ok(value) => value
    }
    index_by_window.set(id.value(), index)
    states.push(ManagedWindow::new(id, view, metrics, present_on_start))
    surface_recoveries.push(RendererRecovery::new(config~))
  }
  Ok({
    states,
    surface_recoveries,
    device_recovery: RendererRecovery::new(config~),
    index_by_window,
    supports_frame_scheduling,
    exiting: Ref(false),
    total_frames: 0,
    total_events: 0,
    destroyed_windows: 0,
    ticks: 0,
  })
}

///|
pub fn[V] MultiWindowRecoveryRuntime::device_state(
  self : MultiWindowRecoveryRuntime[V],
) -> RendererState {
  self.device_recovery.state()
}

///|
pub fn[V] MultiWindowRecoveryRuntime::window_state(
  self : MultiWindowRecoveryRuntime[V],
  window : @platform.WindowId,
) -> RendererState? {
  match self.index_by_window.get(window.value()) {
    None => None
    Some(index) =>
      if !(self.device_recovery.state() is Ready) {
        Some(self.device_recovery.state())
      } else {
        Some(self.surface_recoveries[index].state())
      }
  }
}

///|
pub fn[V] MultiWindowRecoveryRuntime::device_attempts(
  self : MultiWindowRecoveryRuntime[V],
) -> Int32 {
  self.device_recovery.attempts()
}

///|
pub fn[V] MultiWindowRecoveryRuntime::surface_attempts(
  self : MultiWindowRecoveryRuntime[V],
  window : @platform.WindowId,
) -> Int32? {
  match self.index_by_window.get(window.value()) {
    None => None
    Some(index) => Some(self.surface_recoveries[index].attempts())
  }
}

///|
pub fn[V] MultiWindowRecoveryRuntime::ticks(
  self : MultiWindowRecoveryRuntime[V],
) -> Int32 {
  self.ticks
}

///|
pub fn[V] MultiWindowRecoveryRuntime::outcome(
  self : MultiWindowRecoveryRuntime[V],
  reason : RunStopReason,
) -> MultiWindowOutcome {
  {
    reason,
    total_frames: self.total_frames,
    total_events: self.total_events,
    destroyed_windows: self.destroyed_windows,
    remaining_windows: self.states.length() - self.destroyed_windows,
  }
}

///|
fn[V] MultiWindowRecoveryRuntime::live_window_ids(
  self : MultiWindowRecoveryRuntime[V],
) -> Array[@platform.WindowId] {
  let ids : Array[@platform.WindowId] = []
  for state in self.states {
    if !state.closing && !state.destroyed {
      ids.push(state.id)
    }
  }
  ids
}

///|
/// Explicitly start a fresh surface recovery episode for `window` (for example
/// after `Unavailable`). Refuses to revive a window that is closing or
/// destroyed.
pub fn[V] MultiWindowRecoveryRuntime::restart_surface_recovery(
  self : MultiWindowRecoveryRuntime[V],
  window : @platform.WindowId,
  now_ms : UInt64,
) -> Bool {
  match self.index_by_window.get(window.value()) {
    None => false
    Some(index) => {
      let state = self.states[index]
      if state.closing || state.destroyed {
        false
      } else {
        self.surface_recoveries[index].begin_explicit_recovery(now_ms)
        true
      }
    }
  }
}

///|
/// Explicitly start a fresh shared-device recovery episode across all live
/// windows. Refuses to revive when every window is already closing or
/// destroyed.
pub fn[V] MultiWindowRecoveryRuntime::restart_device_recovery(
  self : MultiWindowRecoveryRuntime[V],
  now_ms : UInt64,
) -> Bool {
  if self.live_window_ids().length() == 0 {
    false
  } else {
    self.device_recovery.begin_explicit_recovery(now_ms)
    true
  }
}

///|
fn[B : @platform.Backend, V] apply_device_scope_outcome(
  backend : B,
  states : Array[ManagedWindow[V]],
  outcome : EventOutcome,
  exiting : Ref[Bool],
) -> Result[Unit, @diagnostics.FrameworkError] {
  if outcome.exit {
    return begin_app_exit(backend, states, exiting)
  } else if outcome.close {
    for state in states {
      match close_managed_window(backend, state) {
        Err(error) => return Err(error)
        Ok(_) => ()
      }
    }
  } else if outcome.repaint && !exiting.val {
    for state in states {
      if !state.closing && !state.destroyed {
        state.dirty = true
      }
    }
  }
  Ok(())
}

///|
fn tighten_poll_timeout(current : Int32, step : RecoveryStep) -> Int32 {
  match step {
    Attempt(_) | Exhausted(_) => 0
    WaitMs(wait_ms) => clamp_recovery_wait_ms(current, wait_ms)
    AlreadyUnavailable => current
  }
}

///|
/// Advance the multi-window recovery runtime by one bounded step. Pass
/// `timeout_ms=0` to pump non-blockingly inside an external host event loop.
pub fn[B : @platform.Backend, V : WindowView] MultiWindowRecoveryRuntime::step(
  self : MultiWindowRecoveryRuntime[V],
  backend : B,
  recover : (RecoveryScope) -> Result[Unit, @diagnostics.FrameworkError],
  now_ms : () -> UInt64,
  on_renderer_state~ : (
    RecoveryScope,
    RendererState,
    @diagnostics.FrameworkError?,
  ) -> Result[EventOutcome, @diagnostics.FrameworkError] = fn(_, _, _) {
    Ok(EventOutcome::none())
  },
  timeout_ms~ : Int32 = 16,
) -> Result[PumpStep, @diagnostics.FrameworkError] {
  if timeout_ms < 0 {
    return Err(app_error("window_runtime", "timeout must be non-negative"))
  }
  if self.destroyed_windows >= self.states.length() {
    return Ok(Completed(self.outcome(Destroyed)))
  }
  self.ticks += 1

  // Phase 1: advance shared device recovery or per-window surface recovery.
  if self.device_recovery.state() is Recovering {
    let live_ids = self.live_window_ids()
    if live_ids.length() > 0 {
      match self.device_recovery.next_step(now_ms()) {
        Attempt(_) =>
          match recover(SharedDevice(live_ids)) {
            Ok(_) => {
              self.device_recovery.record_success()
              for index = 0; index < self.states.length(); index = index + 1 {
                let state = self.states[index]
                if !state.closing && !state.destroyed {
                  self.surface_recoveries[index].record_success()
                  state.waiting_for_frame = false
                  state.dirty = true
                }
              }
              let outcome = match
                on_renderer_state(SharedDevice(live_ids), Ready, None) {
                Err(error) => return Err(error)
                Ok(value) => value
              }
              match
                apply_device_scope_outcome(
                  backend,
                  self.states,
                  outcome,
                  self.exiting,
                ) {
                Err(error) => return Err(error)
                Ok(_) => ()
              }
            }
            Err(err) =>
              match self.device_recovery.record_failure(now_ms(), err) {
                Exhausted(exhausted_err) => {
                  for state in self.states {
                    state.dirty = false
                    state.waiting_for_frame = false
                  }
                  let outcome = match
                    on_renderer_state(
                      SharedDevice(live_ids),
                      Unavailable,
                      Some(exhausted_err),
                    ) {
                    Err(error) => return Err(error)
                    Ok(value) => value
                  }
                  match
                    apply_device_scope_outcome(
                      backend,
                      self.states,
                      outcome,
                      self.exiting,
                    ) {
                    Err(error) => return Err(error)
                    Ok(_) => ()
                  }
                }
                _ => ()
              }
          }
        Exhausted(exhausted_err) => {
          for state in self.states {
            state.dirty = false
            state.waiting_for_frame = false
          }
          let outcome = match
            on_renderer_state(
              SharedDevice(live_ids),
              Unavailable,
              Some(exhausted_err),
            ) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
          match
            apply_device_scope_outcome(
              backend,
              self.states,
              outcome,
              self.exiting,
            ) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        }
        WaitMs(_) | AlreadyUnavailable => ()
      }
    }
  } else if self.device_recovery.state() is Ready {
    for index = 0; index < self.states.length(); index = index + 1 {
      let state = self.states[index]
      let surface_recovery = self.surface_recoveries[index]
      if !state.closing &&
        !state.destroyed &&
        surface_recovery.state() is Recovering {
        match surface_recovery.next_step(now_ms()) {
          Attempt(_) =>
            match recover(Surface(state.id)) {
              Ok(_) => {
                surface_recovery.record_success()
                state.waiting_for_frame = false
                state.dirty = true
                let outcome = match
                  on_renderer_state(Surface(state.id), Ready, None) {
                  Err(error) => return Err(error)
                  Ok(value) => value
                }
                match
                  apply_managed_outcome(
                    backend,
                    self.states,
                    state,
                    outcome,
                    self.exiting,
                  ) {
                  Err(error) => return Err(error)
                  Ok(_) => ()
                }
              }
              Err(err) =>
                match surface_recovery.record_failure(now_ms(), err) {
                  Exhausted(exhausted_err) => {
                    state.dirty = false
                    state.waiting_for_frame = false
                    let outcome = match
                      on_renderer_state(
                        Surface(state.id),
                        Unavailable,
                        Some(exhausted_err),
                      ) {
                      Err(error) => return Err(error)
                      Ok(value) => value
                    }
                    match
                      apply_managed_outcome(
                        backend,
                        self.states,
                        state,
                        outcome,
                        self.exiting,
                      ) {
                      Err(error) => return Err(error)
                      Ok(_) => ()
                    }
                  }
                  _ => ()
                }
            }
          Exhausted(exhausted_err) => {
            state.dirty = false
            state.waiting_for_frame = false
            let outcome = match
              on_renderer_state(
                Surface(state.id),
                Unavailable,
                Some(exhausted_err),
              ) {
              Err(error) => return Err(error)
              Ok(value) => value
            }
            match
              apply_managed_outcome(
                backend,
                self.states,
                state,
                outcome,
                self.exiting,
              ) {
              Err(error) => return Err(error)
              Ok(_) => ()
            }
          }
          WaitMs(_) | AlreadyUnavailable => ()
        }
      }
    }
  }

  // Phase 2: present ready windows; isolate SurfaceLost per window and escalate DeviceLost across the shared device.
  if self.device_recovery.state() is Ready {
    for index = 0; index < self.states.length(); index = index + 1 {
      let state = self.states[index]
      let surface_recovery = self.surface_recoveries[index]
      if surface_recovery.state() is Ready && state.can_present() {
        match app_try_present_window(backend, state) {
          Ok(Presented) => {
            self.total_frames += 1
            let outcome = match state.view.after_present(state.metrics) {
              Err(error) => return Err(error)
              Ok(value) => value
            }
            match
              apply_managed_outcome(
                backend,
                self.states,
                state,
                outcome,
                self.exiting,
              ) {
              Err(error) => return Err(error)
              Ok(_) => ()
            }
          }
          Ok(DeferredBusy) => ()
          Err(err) =>
            if err.code() is @diagnostics.DeviceLost {
              for target in self.states {
                target.waiting_for_frame = false
              }
              if self.device_recovery.on_loss(now_ms(), err) {
                let live_ids = self.live_window_ids()
                let outcome = match
                  on_renderer_state(
                    SharedDevice(live_ids),
                    Recovering,
                    Some(err),
                  ) {
                  Err(error) => return Err(error)
                  Ok(value) => value
                }
                match
                  apply_device_scope_outcome(
                    backend,
                    self.states,
                    outcome,
                    self.exiting,
                  ) {
                  Err(error) => return Err(error)
                  Ok(_) => ()
                }
              }
              break
            } else if err.code() is @diagnostics.SurfaceLost {
              state.waiting_for_frame = false
              if surface_recovery.on_loss(now_ms(), err) {
                let outcome = match
                  on_renderer_state(Surface(state.id), Recovering, Some(err)) {
                  Err(error) => return Err(error)
                  Ok(value) => value
                }
                match
                  apply_managed_outcome(
                    backend,
                    self.states,
                    state,
                    outcome,
                    self.exiting,
                  ) {
                  Err(error) => return Err(error)
                  Ok(_) => ()
                }
              }
            } else {
              return Err(err)
            }
        }
      } else if surface_recovery.state() is Unavailable {
        state.dirty = false
        state.waiting_for_frame = false
      }
    }
  } else if self.device_recovery.state() is Unavailable {
    for state in self.states {
      state.dirty = false
      state.waiting_for_frame = false
    }
  }

  // Phase 3: compute bounded poll timeout and yield to backend.next_event (never spinning when FrameScheduling is absent).
  let mut poll_timeout = timeout_ms
  if self.device_recovery.state() is Recovering &&
    self.live_window_ids().length() > 0 {
    poll_timeout = tighten_poll_timeout(
      poll_timeout,
      self.device_recovery.peek_step(now_ms()),
    )
  } else if self.device_recovery.state() is Ready {
    for index = 0; index < self.states.length(); index = index + 1 {
      let state = self.states[index]
      let surface_recovery = self.surface_recoveries[index]
      if !state.closing &&
        !state.destroyed &&
        surface_recovery.state() is Recovering {
        poll_timeout = tighten_poll_timeout(
          poll_timeout,
          surface_recovery.peek_step(now_ms()),
        )
      }
    }
  }

  let event = match backend.next_event(timeout_ms=poll_timeout) {
    Err(error) => return Err(error)
    Ok(None) => {
      if !self.supports_frame_scheduling {
        for state in self.states {
          state.waiting_for_frame = false
        }
      }
      for state in self.states {
        if !state.destroyed && !state.closing {
          let outcome = match state.view.on_idle(state.metrics) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
          match
            apply_managed_outcome(
              backend,
              self.states,
              state,
              outcome,
              self.exiting,
            ) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        }
      }
      return if self.destroyed_windows >= self.states.length() {
        Ok(Completed(self.outcome(Destroyed)))
      } else {
        Ok(Running)
      }
    }
    Ok(Some(value)) => value
  }
  if !self.supports_frame_scheduling {
    for state in self.states {
      state.waiting_for_frame = false
    }
  }
  match self.index_by_window.get(event.window().value()) {
    Some(index) => {
      let state = self.states[index]
      if event.sequence() <= state.last_sequence {
        return Err(
          app_error("window_event_sequence", "event sequence did not increase"),
        )
      }
      state.last_sequence = event.sequence()
      if event.kind() is @platform.Destroyed {
        if !state.destroyed {
          state.destroyed = true
          state.dirty = false
          state.waiting_for_frame = false
          self.destroyed_windows += 1
        }
      } else {
        if event.kind() is @platform.FrameCompleted {
          state.on_frame_completed()
        }
        if !state.closing && !state.destroyed {
          self.total_events += 1
          let kind = event.kind()
          if kind is @platform.Resized(width=_, height=_) ||
            kind is @platform.ScaleChanged {
            state.metrics = match app_sample_metrics(backend, state.id) {
              Err(error) => return Err(error)
              Ok(value) => value
            }
          }
          let outcome = match state.view.handle_event(event, state.metrics) {
            Err(error) => return Err(error)
            Ok(value) => value
          }
          match
            apply_managed_outcome(
              backend,
              self.states,
              state,
              outcome,
              self.exiting,
            ) {
            Err(error) => return Err(error)
            Ok(_) => ()
          }
        }
      }
    }
    None =>
      if event.kind() is @platform.ExitRequested {
        for state in self.states {
          if !state.destroyed && !state.closing {
            self.total_events += 1
            let outcome = match state.view.handle_event(event, state.metrics) {
              Err(error) => return Err(error)
              Ok(value) => value
            }
            match
              apply_managed_outcome(
                backend,
                self.states,
                state,
                outcome,
                self.exiting,
              ) {
              Err(error) => return Err(error)
              Ok(_) => ()
            }
          }
        }
      }
  }
  if self.destroyed_windows >= self.states.length() {
    Ok(Completed(self.outcome(Destroyed)))
  } else {
    Ok(Running)
  }
}

///|
/// Opt-in multi-window runtime with isolated per-window `SurfaceLost` recovery
/// and coordinated shared `DeviceLost` recovery. Existing `run_windows` keeps
/// its strict fail-fast error contract.
pub fn[B : @platform.Backend, V : WindowView] run_windows_with_recovery(
  backend : B,
  windows : Array[(@platform.WindowId, V)],
  recover : (RecoveryScope) -> Result[Unit, @diagnostics.FrameworkError],
  now_ms : () -> UInt64,
  on_renderer_state~ : (
    RecoveryScope,
    RendererState,
    @diagnostics.FrameworkError?,
  ) -> Result[EventOutcome, @diagnostics.FrameworkError] = fn(_, _, _) {
    Ok(EventOutcome::none())
  },
  config~ : RecoveryConfig = RecoveryConfig::standard(),
  timeout_ms~ : Int32 = 16,
  max_ticks~ : Int32? = None,
  present_on_start~ : Bool = true,
) -> Result[MultiWindowOutcome, @diagnostics.FrameworkError] {
  if timeout_ms < 0 {
    return Err(app_error("window_runtime", "timeout must be non-negative"))
  }
  match max_ticks {
    Some(limit) if limit < 0 =>
      return Err(app_error("window_runtime", "max_ticks must be non-negative"))
    _ => ()
  }
  let runtime = match
    MultiWindowRecoveryRuntime::new(
      backend,
      windows,
      config~,
      present_on_start~,
    ) {
    Err(error) => return Err(error)
    Ok(value) => value
  }
  while true {
    if max_ticks is Some(limit) && runtime.ticks() >= limit {
      return Ok(runtime.outcome(MaxTicks))
    }
    match
      runtime.step(backend, recover, now_ms, on_renderer_state~, timeout_ms~) {
      Err(error) => return Err(error)
      Ok(Completed(outcome)) => return Ok(outcome)
      Ok(Running) => ()
    }
  }
  Ok(runtime.outcome(Destroyed))
}
