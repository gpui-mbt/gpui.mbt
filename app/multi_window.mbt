///|
/// Aggregate outcome of running multiple windows on one `Backend`.
pub(all) struct MultiWindowOutcome {
  reason : RunStopReason
  total_frames : Int32
  total_events : Int32
  destroyed_windows : Int32
  remaining_windows : Int32
}

///|
pub fn MultiWindowOutcome::reason(self : MultiWindowOutcome) -> RunStopReason {
  self.reason
}

///|
pub fn MultiWindowOutcome::total_frames(self : MultiWindowOutcome) -> Int32 {
  self.total_frames
}

///|
pub fn MultiWindowOutcome::total_events(self : MultiWindowOutcome) -> Int32 {
  self.total_events
}

///|
pub fn MultiWindowOutcome::destroyed_windows(
  self : MultiWindowOutcome,
) -> Int32 {
  self.destroyed_windows
}

///|
pub fn MultiWindowOutcome::remaining_windows(
  self : MultiWindowOutcome,
) -> Int32 {
  self.remaining_windows
}

///|
fn[B : @platform.Backend, V] close_managed_window(
  backend : B,
  state : ManagedWindow[V],
) -> Result[Unit, @diagnostics.FrameworkError] {
  state.dirty = false
  state.waiting_for_frame = false
  if !state.destroyed && !state.closing {
    match backend.destroy_window(state.id) {
      Err(error) => return Err(error)
      Ok(_) => ()
    }
    state.closing = true
  }
  Ok(())
}

///|
fn[B : @platform.Backend, V] begin_app_exit(
  backend : B,
  states : Array[ManagedWindow[V]],
  exiting : Ref[Bool],
) -> Result[Unit, @diagnostics.FrameworkError] {
  if !exiting.val {
    match backend.request_exit() {
      Err(error) => return Err(error)
      Ok(_) => ()
    }
    exiting.val = true
  }
  for target in states {
    match close_managed_window(backend, target) {
      Err(error) => return Err(error)
      Ok(_) => ()
    }
  }
  Ok(())
}

///|
fn[B : @platform.Backend, V] apply_managed_outcome(
  backend : B,
  states : Array[ManagedWindow[V]],
  state : ManagedWindow[V],
  outcome : EventOutcome,
  exiting : Ref[Bool],
) -> Result[Unit, @diagnostics.FrameworkError] {
  if outcome.exit {
    return begin_app_exit(backend, states, exiting)
  } else if outcome.close {
    return close_managed_window(backend, state)
  } else if outcome.repaint &&
    !exiting.val &&
    !state.closing &&
    !state.destroyed {
    state.dirty = true
  }
  Ok(())
}

///|
/// Run multiple windows on one `Backend`, keeping per-window metrics, scenes,
/// `Busy` frame-in-flight waits, monotonic event sequences, and close/destroy
/// lifecycles isolated. A `Busy` window never blocks sibling windows' input,
/// redraws, or shutdown.
pub fn[B : @platform.Backend, V : WindowView] run_windows(
  backend : B,
  windows : Array[(@platform.WindowId, V)],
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
  if windows.length() == 0 {
    return Err(app_error("multi_window_runtime", "windows must not be empty"))
  }
  let supports_frame_scheduling = app_supports_frame_scheduling(backend)
  let states : Array[ManagedWindow[V]] = []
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
  }
  let mut total_frames = 0
  let mut total_events = 0
  let mut destroyed_windows = 0
  let mut ticks = 0
  let exiting = Ref(false)
  while destroyed_windows < states.length() {
    if max_ticks is Some(limit) && ticks >= limit {
      return Ok({
        reason: MaxTicks,
        total_frames,
        total_events,
        destroyed_windows,
        remaining_windows: states.length() - destroyed_windows,
      })
    }
    ticks += 1
    for state in states {
      if state.can_present() {
        match app_try_present_window(backend, state) {
          Err(error) => return Err(error)
          Ok(DeferredBusy) => ()
          Ok(Presented) => {
            total_frames += 1
            let outcome = match state.view.after_present(state.metrics) {
              Err(error) => return Err(error)
              Ok(value) => value
            }
            match
              apply_managed_outcome(backend, states, state, outcome, exiting) {
              Err(error) => return Err(error)
              Ok(_) => ()
            }
          }
        }
      }
    }
    let event = match backend.next_event(timeout_ms~) {
      Err(error) => return Err(error)
      Ok(None) => {
        if !supports_frame_scheduling {
          for state in states {
            state.waiting_for_frame = false
          }
        }
        for state in states {
          if !state.destroyed && !state.closing {
            let outcome = match state.view.on_idle(state.metrics) {
              Err(error) => return Err(error)
              Ok(value) => value
            }
            match
              apply_managed_outcome(backend, states, state, outcome, exiting) {
              Err(error) => return Err(error)
              Ok(_) => ()
            }
          }
        }
        continue
      }
      Ok(Some(value)) => value
    }
    if !supports_frame_scheduling {
      for state in states {
        state.waiting_for_frame = false
      }
    }
    match index_by_window.get(event.window().value()) {
      Some(index) => {
        let state = states[index]
        if event.sequence() <= state.last_sequence {
          return Err(
            app_error(
              "window_event_sequence", "event sequence did not increase",
            ),
          )
        }
        state.last_sequence = event.sequence()
        if event.kind() is @platform.Destroyed {
          if !state.destroyed {
            state.destroyed = true
            state.dirty = false
            state.waiting_for_frame = false
            destroyed_windows += 1
          }
        } else {
          if event.kind() is @platform.FrameCompleted {
            state.on_frame_completed()
          }
          if !state.closing && !state.destroyed {
            total_events += 1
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
              apply_managed_outcome(backend, states, state, outcome, exiting) {
              Err(error) => return Err(error)
              Ok(_) => ()
            }
          }
        }
      }
      None =>
        if event.kind() is @platform.ExitRequested {
          for state in states {
            if !state.destroyed && !state.closing {
              total_events += 1
              let outcome = match
                state.view.handle_event(event, state.metrics) {
                Err(error) => return Err(error)
                Ok(value) => value
              }
              match
                apply_managed_outcome(backend, states, state, outcome, exiting) {
                Err(error) => return Err(error)
                Ok(_) => ()
              }
            }
          }
        }
    }
  }
  Ok({
    reason: Destroyed,
    total_frames,
    total_events,
    destroyed_windows,
    remaining_windows: 0,
  })
}
