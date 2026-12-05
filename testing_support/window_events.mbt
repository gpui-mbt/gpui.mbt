///|
/// Display events observed by the app.
#derive(Eq)
pub(all) enum DisplayEvent {
  DisplayAdded(Int32)
  DisplayChanged(Int32)
  DisplayRemoved(Int32)
}

///|
/// A window display observer notification.
#derive(Eq)
pub(all) struct DisplayNotification {
  display : Int32?
  hertz : Int32?
}

///|
/// App display table and a window tracking one display.
pub struct DisplayTrackingModel {
  priv displays : Map[Int32, Int32?]
  priv app_events : Array[DisplayEvent]
  priv window_display : Ref[Int32?]
  priv notifications : Array[DisplayNotification]
}

///|
pub fn DisplayTrackingModel::new() -> DisplayTrackingModel {
  {
    displays: Map([]),
    app_events: [],
    window_display: Ref(None),
    notifications: [],
  }
}

///|
pub fn DisplayTrackingModel::connect_display(
  self : DisplayTrackingModel,
  id : Int32,
  hertz : Int32?,
) -> Unit {
  self.displays[id] = hertz
  self.app_events.push(DisplayAdded(id))
}

///|
pub fn DisplayTrackingModel::move_window_to_display(
  self : DisplayTrackingModel,
  id : Int32,
) -> Unit {
  if self.window_display.val == Some(id) {
    return
  }
  self.window_display.val = Some(id)
  let hertz : Int32? = match self.displays.get(id) {
    Some(value) => value
    None => None
  }
  self.notifications.push({ display: Some(id), hertz, })
}

///|
pub fn DisplayTrackingModel::change_interval(
  self : DisplayTrackingModel,
  id : Int32,
  hertz : Int32?,
) -> Unit {
  let current : Int32? = match self.displays.get(id) {
    Some(value) => value
    None => None
  }
  if current == hertz {
    return
  }
  self.displays[id] = hertz
  self.app_events.push(DisplayChanged(id))
  if self.window_display.val == Some(id) {
    self.notifications.push({ display: Some(id), hertz, })
  }
}

///|
pub fn DisplayTrackingModel::remove_display(
  self : DisplayTrackingModel,
  id : Int32,
) -> Unit {
  self.displays.remove(id)
  self.app_events.push(DisplayRemoved(id))
}

///|
pub fn DisplayTrackingModel::notifications(
  self : DisplayTrackingModel,
) -> Array[DisplayNotification] {
  self.notifications.copy()
}

///|
pub fn DisplayTrackingModel::app_events(
  self : DisplayTrackingModel,
) -> Array[DisplayEvent] {
  self.app_events.copy()
}

///|
/// Bounds observers can open a window with the new bounds.
pub struct BoundsOpenModel {
  priv width : Ref[Double]
  priv height : Ref[Double]
  priv opened : Ref[Bool]
}

///|
pub fn BoundsOpenModel::new(size : (Double, Double)) -> BoundsOpenModel {
  { width: Ref(size.0), height: Ref(size.1), opened: Ref(false), }
}

///|
pub fn BoundsOpenModel::resize(
  self : BoundsOpenModel,
  width : Double,
  height : Double,
) -> Unit {
  self.width.val = width
  self.height.val = height
  self.opened.val = true
}

///|
pub fn BoundsOpenModel::opened_size(
  self : BoundsOpenModel,
) -> (Double, Double)? {
  if self.opened.val {
    Some((self.width.val, self.height.val))
  } else {
    None
  }
}

///|
/// Native close defers app mutation until the event loop is parked.
pub struct NativeCloseModel {
  priv windows : Map[Int32, Bool]
  priv pending_close : Ref[Int32?]
}

///|
pub fn NativeCloseModel::new(windows : Array[Int32]) -> NativeCloseModel {
  let map : Map[Int32, Bool] = Map([])
  for id in windows {
    map[id] = true
  }
  { windows: map, pending_close: Ref(None), }
}

///|
pub fn NativeCloseModel::simulate_close(
  self : NativeCloseModel,
  id : Int32,
) -> Unit {
  self.pending_close.val = Some(id)
}

///|
pub fn NativeCloseModel::contains(self : NativeCloseModel, id : Int32) -> Bool {
  self.windows.contains(id)
}

///|
pub fn NativeCloseModel::run_until_parked(self : NativeCloseModel) -> Unit {
  match self.pending_close.val {
    Some(id) => {
      self.windows.remove(id)
      self.pending_close.val = None
    }
    None => ()
  }
}

///|
/// Cursor style changes from drag activity before the next paint.
pub struct DragCursorModel {
  priv cursor : Ref[String]
  priv dragging : Ref[Bool]
}

///|
pub fn DragCursorModel::new() -> DragCursorModel {
  { cursor: Ref("IBeam"), dragging: Ref(false), }
}

///|
pub fn DragCursorModel::mouse_down(self : DragCursorModel) -> Unit {
  ignore(self)
}

///|
pub fn DragCursorModel::start_drag(self : DragCursorModel) -> Unit {
  self.dragging.val = true
  self.cursor.val = "ResizeColumn"
}

///|
pub fn DragCursorModel::mouse_up(self : DragCursorModel) -> Unit {
  self.dragging.val = false
}

///|
pub fn DragCursorModel::draw(self : DragCursorModel) -> Unit {
  if !self.dragging.val && self.cursor.val == "ResizeColumn" {
    self.cursor.val = "IBeam"
  }
}

///|
pub fn DragCursorModel::cursor(self : DragCursorModel) -> String {
  self.cursor.val
}

///|
/// Standalone modifier sequence pending input with a dispatch timeout.
pub struct PendingModifierModel {
  priv pending : Ref[Int32]
  priv action_count : Ref[Int32]
  priv deadline : Ref[Int32]
  priv now : Ref[Int32]
}

///|
pub fn PendingModifierModel::new() -> PendingModifierModel {
  { pending: Ref(0), action_count: Ref(0), deadline: Ref(0), now: Ref(0), }
}

///|
/// A full press/release of the standalone modifier.
pub fn PendingModifierModel::modifier_sequence(
  self : PendingModifierModel,
  now : Int32,
) -> Unit {
  self.now.val = now
  if self.pending.val == 0 {
    self.pending.val = 1
    self.deadline.val = now + 500
  } else {
    self.pending.val = self.pending.val + 1
    if self.pending.val >= 2 {
      self.pending.val = 0
      self.deadline.val = 0
      self.action_count.val = self.action_count.val + 1
    }
  }
}

///|
pub fn PendingModifierModel::advance(
  self : PendingModifierModel,
  now : Int32,
) -> Unit {
  self.now.val = now
}

///|
pub fn PendingModifierModel::run_until_parked(
  self : PendingModifierModel,
) -> Unit {
  if self.deadline.val > 0 && self.now.val >= self.deadline.val {
    self.pending.val = 0
    self.deadline.val = 0
  }
}

///|
pub fn PendingModifierModel::has_pending(self : PendingModifierModel) -> Bool {
  self.pending.val > 0
}

///|
pub fn PendingModifierModel::action_count(self : PendingModifierModel) -> Int32 {
  self.action_count.val
}
