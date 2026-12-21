///|
/// Copied platform event alias used by scripted signatures.
pub type ScriptedEvent = @platform.Event

///|
/// Copied platform window identity alias used by scripted signatures.
pub type ScriptedWindowId = @platform.WindowId

///|
priv struct ScriptedWindowState {
  mut width : Double
  mut height : Double
  mut scale : Double
  mut next_sequence : Int64
  presents : Array[@scene.SceneSnapshot]
  present_failures : Array[@diagnostics.FrameworkError]
  mut frame_in_flight : Bool
  mut busy_rejections : Int32
  mut destroy_calls : Int32
  mut close_calls : Int32
}

///|
fn ScriptedWindowState::new(
  width : Double,
  height : Double,
  scale : Double,
) -> ScriptedWindowState {
  {
    width,
    height,
    scale,
    next_sequence: 1L,
    presents: [],
    present_failures: [],
    frame_in_flight: false,
    busy_rejections: 0,
    destroy_calls: 0,
    close_calls: 0,
  }
}

///|
/// Deterministic in-memory backend for application-runtime and backend tests.
/// It owns no native resources and presents only copied scene snapshots.
pub struct ScriptedBackend {
  priv primary_window : @platform.WindowId
  priv windows : Map[Int64, ScriptedWindowState]
  priv mut next_window_id : Int64
  priv events : Array[@platform.Event]
  priv mut stop_calls : Int32
  priv mut exit_calls : Int32
  priv mut wake_calls : Int32
  priv mut failure : @diagnostics.FrameworkError?
  priv present_failures : Array[@diagnostics.FrameworkError]
  priv mut busy_until_frame_completed : Bool
  priv mut frame_scheduling_supported : Bool
  priv mut destroy_emits_destroyed : Bool
}

///|
/// Create one scripted window with a caller-supplied logical size and scale.
pub fn ScriptedBackend::new(
  width : Double,
  height : Double,
  scale : Double,
) -> Result[ScriptedBackend, @diagnostics.FrameworkError] {
  if !scripted_finite(width) ||
    !scripted_finite(height) ||
    !scripted_finite(scale) ||
    width <= 0.0 ||
    height <= 0.0 ||
    scale <= 0.0 {
    return Err(scripted_error("new", "invalid window metrics"))
  }
  let primary_window = @platform.WindowId::new(1L)
  let windows : Map[Int64, ScriptedWindowState] = Map([
    (1L, ScriptedWindowState::new(width, height, scale)),
  ])
  Ok({
    primary_window,
    windows,
    next_window_id: 2L,
    events: [],
    stop_calls: 0,
    exit_calls: 0,
    wake_calls: 0,
    failure: None,
    present_failures: [],
    busy_until_frame_completed: false,
    frame_scheduling_supported: true,
    destroy_emits_destroyed: true,
  })
}

///|
fn scripted_finite(value : Double) -> Bool {
  !value.is_nan() && !value.is_inf()
}

///|
fn scripted_error(
  operation : String,
  message : String,
) -> @diagnostics.FrameworkError {
  @diagnostics.FrameworkError::new(
    @diagnostics.InvalidInput,
    operation,
    subsystem="platform-testing",
    backend="scripted-backend",
    message~,
  )
}

///|
fn ScriptedBackend::window_state(
  self : ScriptedBackend,
  window : @platform.WindowId,
  operation : String,
) -> Result[ScriptedWindowState, @diagnostics.FrameworkError] {
  match self.windows.get(window.value()) {
    Some(state) => Ok(state)
    None => Err(scripted_error(operation, "unknown window"))
  }
}

///|
pub fn ScriptedBackend::window(self : ScriptedBackend) -> ScriptedWindowId {
  self.primary_window
}

///|
/// Add another scripted window with independent metrics and sequence counter.
pub fn ScriptedBackend::add_window(
  self : ScriptedBackend,
  width : Double,
  height : Double,
  scale : Double,
) -> Result[ScriptedWindowId, @diagnostics.FrameworkError] {
  if !scripted_finite(width) ||
    !scripted_finite(height) ||
    !scripted_finite(scale) ||
    width <= 0.0 ||
    height <= 0.0 ||
    scale <= 0.0 {
    return Err(scripted_error("add_window", "invalid window metrics"))
  }
  if self.next_window_id == 9223372036854775807L {
    return Err(scripted_error("add_window", "window identity exhausted"))
  }
  let id = @platform.WindowId::new(self.next_window_id)
  self.next_window_id += 1L
  self.windows.set(id.value(), ScriptedWindowState::new(width, height, scale))
  Ok(id)
}

///|
/// Enqueue a copied event for the primary scripted window. Sequence numbers
/// increase monotonically from one per window.
pub fn ScriptedBackend::enqueue(
  self : ScriptedBackend,
  kind : @platform.EventKind,
  scale : Double,
) -> Result[ScriptedEvent, @diagnostics.FrameworkError] {
  self.enqueue_for(self.primary_window, kind, scale)
}

///|
/// Enqueue a copied event for a specific scripted window.
pub fn ScriptedBackend::enqueue_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
  kind : @platform.EventKind,
  scale : Double,
) -> Result[ScriptedEvent, @diagnostics.FrameworkError] {
  if !scripted_finite(scale) || scale <= 0.0 {
    return Err(scripted_error("enqueue", "invalid event scale"))
  }
  let state = match self.window_state(window, "enqueue") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  if state.next_sequence == 9223372036854775807L {
    return Err(scripted_error("enqueue", "event sequence exhausted"))
  }
  let event = @platform.Event::new(window, state.next_sequence, scale, kind)
  state.next_sequence += 1L
  self.events.push(event)
  Ok(event)
}

///|
/// Enqueue an event with an explicit sequence for the primary window.
pub fn ScriptedBackend::enqueue_with_sequence(
  self : ScriptedBackend,
  kind : @platform.EventKind,
  scale : Double,
  sequence : Int64,
) -> Result[Unit, @diagnostics.FrameworkError] {
  self.enqueue_with_sequence_for(self.primary_window, kind, scale, sequence)
}

///|
/// Enqueue an event with an explicit sequence for a specific window.
pub fn ScriptedBackend::enqueue_with_sequence_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
  kind : @platform.EventKind,
  scale : Double,
  sequence : Int64,
) -> Result[Unit, @diagnostics.FrameworkError] {
  if !scripted_finite(scale) ||
    scale <= 0.0 ||
    sequence < 0L ||
    sequence >= 9223372036854775807L {
    return Err(scripted_error("enqueue_with_sequence", "invalid event"))
  }
  match self.window_state(window, "enqueue_with_sequence") {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  self.events.push(@platform.Event::new(window, sequence, scale, kind))
  Ok(())
}

///|
pub fn ScriptedBackend::set_metrics(
  self : ScriptedBackend,
  width : Double,
  height : Double,
  scale : Double,
) -> Result[Unit, @diagnostics.FrameworkError] {
  self.set_metrics_for(self.primary_window, width, height, scale)
}

///|
pub fn ScriptedBackend::set_metrics_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
  width : Double,
  height : Double,
  scale : Double,
) -> Result[Unit, @diagnostics.FrameworkError] {
  if !scripted_finite(width) ||
    !scripted_finite(height) ||
    !scripted_finite(scale) ||
    width <= 0.0 ||
    height <= 0.0 ||
    scale <= 0.0 {
    return Err(scripted_error("set_metrics", "invalid window metrics"))
  }
  let state = match self.window_state(window, "set_metrics") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  state.width = width
  state.height = height
  state.scale = scale
  Ok(())
}

///|
pub fn ScriptedBackend::fail_next_event(
  self : ScriptedBackend,
  failure : @diagnostics.FrameworkError,
) -> Unit {
  self.failure = Some(failure)
}

///|
/// Inject a failure to be returned by the next `present` call (FIFO queue).
pub fn ScriptedBackend::fail_next_present(
  self : ScriptedBackend,
  failure : @diagnostics.FrameworkError,
) -> Unit {
  self.present_failures.push(failure)
}

///|
/// Inject a failure to be returned by the next `present` call on a specific window.
pub fn ScriptedBackend::fail_next_present_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
  failure : @diagnostics.FrameworkError,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let state = match self.window_state(window, "fail_next_present_for") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  state.present_failures.push(failure)
  Ok(())
}

///|
/// When enabled, `present` marks the window in-flight and rejects subsequent
/// `present` calls on that window with `Busy` until `FrameCompleted` is
/// consumed via `next_event` (matching `x11/backend.c` semantics).
pub fn ScriptedBackend::set_busy_until_frame_completed(
  self : ScriptedBackend,
  enabled : Bool,
) -> Unit {
  self.busy_until_frame_completed = enabled
  if !enabled {
    for _, state in self.windows {
      state.frame_in_flight = false
    }
  }
}

///|
/// Configure whether `require_capability(FrameScheduling)` succeeds.
pub fn ScriptedBackend::set_frame_scheduling_supported(
  self : ScriptedBackend,
  supported : Bool,
) -> Unit {
  self.frame_scheduling_supported = supported
}

///|
pub fn ScriptedBackend::set_destroy_emits_destroyed(
  self : ScriptedBackend,
  enabled : Bool,
) -> Unit {
  self.destroy_emits_destroyed = enabled
}

///|
pub fn ScriptedBackend::present_count(self : ScriptedBackend) -> Int32 {
  self.present_count_for(self.primary_window)
}

///|
pub fn ScriptedBackend::present_count_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
) -> Int32 {
  match self.windows.get(window.value()) {
    Some(state) => state.presents.length()
    None => 0
  }
}

///|
pub fn ScriptedBackend::busy_rejection_count_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
) -> Int32 {
  match self.windows.get(window.value()) {
    Some(state) => state.busy_rejections
    None => 0
  }
}

///|
pub fn ScriptedBackend::presents(
  self : ScriptedBackend,
) -> Array[@scene.SceneSnapshot] {
  self.presents_for(self.primary_window)
}

///|
pub fn ScriptedBackend::presents_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
) -> Array[@scene.SceneSnapshot] {
  match self.windows.get(window.value()) {
    Some(state) => state.presents.copy()
    None => []
  }
}

///|
pub fn ScriptedBackend::last_present(
  self : ScriptedBackend,
) -> @scene.SceneSnapshot? {
  self.last_present_for(self.primary_window)
}

///|
pub fn ScriptedBackend::last_present_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
) -> @scene.SceneSnapshot? {
  match self.windows.get(window.value()) {
    Some(state) => {
      let count = state.presents.length()
      if count == 0 {
        None
      } else {
        Some(state.presents[count - 1])
      }
    }
    None => None
  }
}

///|
pub fn ScriptedBackend::destroy_count(self : ScriptedBackend) -> Int32 {
  self.destroy_count_for(self.primary_window)
}

///|
pub fn ScriptedBackend::destroy_count_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
) -> Int32 {
  match self.windows.get(window.value()) {
    Some(state) => state.destroy_calls
    None => 0
  }
}

///|
pub fn ScriptedBackend::request_close_count(self : ScriptedBackend) -> Int32 {
  self.request_close_count_for(self.primary_window)
}

///|
pub fn ScriptedBackend::request_close_count_for(
  self : ScriptedBackend,
  window : ScriptedWindowId,
) -> Int32 {
  match self.windows.get(window.value()) {
    Some(state) => state.close_calls
    None => 0
  }
}

///|
pub fn ScriptedBackend::request_exit_count(self : ScriptedBackend) -> Int32 {
  self.exit_calls
}

///|
pub fn ScriptedBackend::stop_count(self : ScriptedBackend) -> Int32 {
  self.stop_calls
}

///|
pub fn ScriptedBackend::wake_count(self : ScriptedBackend) -> Int32 {
  self.wake_calls
}

///|
pub extend ScriptedBackend with @platform.Backend::{
  require_capability,
  stop,
  create_window,
  set_title,
  set_size,
  window_metrics,
  next_event,
  present,
  request_close,
  destroy_window,
  wake,
  request_exit,
}

///|
pub impl @platform.Backend for ScriptedBackend with fn require_capability(
  self,
  capability : @platform.Capability,
) -> Result[Unit, @diagnostics.FrameworkError] {
  if capability is @platform.FrameScheduling && !self.frame_scheduling_supported {
    return Err(
      @diagnostics.FrameworkError::new(
        @diagnostics.UnsupportedCapability,
        "require_capability",
        subsystem="platform-testing",
        backend="scripted-backend",
        message="FrameScheduling disabled in scripted backend",
      ),
    )
  }
  Ok(())
}

///|
pub impl @platform.Backend for ScriptedBackend with fn stop(self) -> Result[
  Unit,
  @diagnostics.FrameworkError,
] {
  self.stop_calls += 1
  Ok(())
}

///|
pub impl @platform.Backend for ScriptedBackend with fn create_window(
  self,
  title : String,
  width : Double,
  height : Double,
) -> Result[ScriptedWindowId, @diagnostics.FrameworkError] {
  ignore(title)
  let primary = match self.window_state(self.primary_window, "create_window") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  match
    self.set_metrics_for(self.primary_window, width, height, primary.scale) {
    Err(error) => Err(error)
    Ok(_) => Ok(self.primary_window)
  }
}

///|
pub impl @platform.Backend for ScriptedBackend with fn set_title(
  self,
  window : ScriptedWindowId,
  title : String,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.window_state(window, "set_title") {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  if title.length() == 0 {
    return Err(scripted_error("set_title", "empty title"))
  }
  Ok(())
}

///|
pub impl @platform.Backend for ScriptedBackend with fn set_size(
  self,
  window : ScriptedWindowId,
  width : Double,
  height : Double,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let state = match self.window_state(window, "set_size") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  self.set_metrics_for(window, width, height, state.scale)
}

///|
pub impl @platform.Backend for ScriptedBackend with fn window_metrics(
  self,
  window : ScriptedWindowId,
) -> Result[(Double, Double, Double), @diagnostics.FrameworkError] {
  let state = match self.window_state(window, "window_metrics") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  Ok((state.width, state.height, state.scale))
}

///|
pub impl @platform.Backend for ScriptedBackend with fn next_event(
  self,
  timeout_ms~ : Int32 = 16,
) -> Result[ScriptedEvent?, @diagnostics.FrameworkError] {
  ignore(timeout_ms)
  match self.failure {
    Some(failure) => {
      self.failure = None
      Err(failure)
    }
    None =>
      if self.events.length() == 0 {
        Ok(None)
      } else {
        let event = self.events.remove(0)
        if event.kind() is @platform.FrameCompleted {
          match self.windows.get(event.window().value()) {
            Some(state) => state.frame_in_flight = false
            None => ()
          }
        }
        Ok(Some(event))
      }
  }
}

///|
pub impl @platform.Backend for ScriptedBackend with fn present(
  self,
  window : ScriptedWindowId,
  snapshot : @scene.SceneSnapshot,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let state = match self.window_state(window, "present") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  if state.present_failures.length() > 0 {
    let err = state.present_failures.remove(0)
    if err.code() is @diagnostics.Busy {
      state.busy_rejections += 1
    }
    return Err(err)
  }
  if self.present_failures.length() > 0 {
    let err = self.present_failures.remove(0)
    if err.code() is @diagnostics.Busy {
      state.busy_rejections += 1
    }
    return Err(err)
  }
  if self.busy_until_frame_completed && state.frame_in_flight {
    state.busy_rejections += 1
    return Err(
      @diagnostics.FrameworkError::new(
        @diagnostics.Busy,
        "present",
        subsystem="platform-testing",
        backend="scripted-backend",
        message="frame already in flight",
      ),
    )
  }
  state.presents.push(snapshot)
  if self.busy_until_frame_completed {
    state.frame_in_flight = true
  }
  Ok(())
}

///|
pub impl @platform.Backend for ScriptedBackend with fn request_close(
  self,
  window : ScriptedWindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let state = match self.window_state(window, "request_close") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  state.close_calls += 1
  Ok(())
}

///|
pub impl @platform.Backend for ScriptedBackend with fn destroy_window(
  self,
  window : ScriptedWindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let state = match self.window_state(window, "destroy_window") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  state.destroy_calls += 1
  if self.destroy_emits_destroyed {
    let _ = self.enqueue_for(window, @platform.Destroyed, state.scale)
  }
  Ok(())
}

///|
pub impl @platform.Backend for ScriptedBackend with fn wake(self) -> Result[
  Unit,
  @diagnostics.FrameworkError,
] {
  self.wake_calls += 1
  let state = match self.window_state(self.primary_window, "wake") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let _ = self.enqueue_for(self.primary_window, @platform.Wake, state.scale)
  Ok(())
}

///|
pub impl @platform.Backend for ScriptedBackend with fn request_exit(self) -> Result[
  Unit,
  @diagnostics.FrameworkError,
] {
  self.exit_calls += 1
  Ok(())
}
