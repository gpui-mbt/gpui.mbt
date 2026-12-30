///|
/// Explicitly stopped, UI-owner-thread Ubuntu/Wayland backend. One host
/// supports multiple concurrent live windows. Native tokens remain private.
pub struct Host {
  priv token : Int32
  priv mut stopped : Bool
}

///|
/// A copied description of one currently bound Wayland output. Geometry, mode,
/// and scale are committed at the last wl_output.done callback; readiness,
/// binding, and surface-enter state reflect current protocol events. Array
/// order is ephemeral and is not a persistent output identifier.
#derive(Eq)
pub(all) struct OutputInfo {
  is_ready : Bool
  has_geometry : Bool
  has_current_mode : Bool
  scale : Int32
  physical_width_mm : Int32
  physical_height_mm : Int32
  subpixel : Int32
  transform : Int32
  mode_width_px : Int32
  mode_height_px : Int32
  refresh_millihz : Int32
  is_entered : Bool
}

///|
pub extend OutputInfo with Eq::{not_equal, equal}

///|
#derive(Eq)
pub(all) enum HostState {
  Running
  Quiescing
  Stopped
}

///|
pub extend HostState with Eq::{not_equal, equal}

///|
extern "C" fn native_start(version : Int32) -> Int32 = "gpui_start"

///|
extern "C" fn native_stop(host : Int32) -> Int32 = "gpui_stop"

///|
extern "C" fn native_state(host : Int32) -> Int32 = "gpui_state"

///|
extern "C" fn native_owner_thread_check(host : Int32) -> Int32 = "gpui_owner_thread_check"

///|
extern "C" fn native_wake(host : Int32) -> Int32 = "gpui_wake"

///|
extern "C" fn native_exit(host : Int32) -> Int32 = "gpui_exit"

///|
#borrow(title)
extern "C" fn native_create_v2(
  host : Int32,
  width : Int32,
  height : Int32,
  title : Bytes,
  length : Int32,
  visible : Int32,
) -> Int32 = "gpui_create_v2"

///|
extern "C" fn native_set_visible(
  host : Int32,
  window : Int32,
  visible : Int32,
) -> Int32 = "gpui_set_visible"

///|
extern "C" fn native_close(host : Int32, window : Int32) -> Int32 = "gpui_close"

///|
extern "C" fn native_destroy(host : Int32, window : Int32) -> Int32 = "gpui_destroy"

///|
#borrow(title)
extern "C" fn native_title(
  host : Int32,
  window : Int32,
  title : Bytes,
  length : Int32,
) -> Int32 = "gpui_title"

///|
extern "C" fn native_size(
  host : Int32,
  window : Int32,
  width : Int32,
  height : Int32,
) -> Int32 = "gpui_size"

///|
#borrow(metrics)
extern "C" fn native_metrics(
  host : Int32,
  window : Int32,
  metrics : FixedArray[Double],
) -> Int32 = "gpui_metrics"

///|
#borrow(records)
extern "C" fn native_output_snapshot(
  abi : Int32,
  host : Int32,
  records : FixedArray[Double],
  capacity : Int32,
) -> Int32 = "gpui_output_snapshot_v1"

///|
#borrow(metrics)
extern "C" fn native_capture_frame_metrics(
  host : Int32,
  window : Int32,
  metrics : FixedArray[Double],
) -> Int32 = "gpui_capture_frame_metrics_v1"

///|
#borrow(output)
extern "C" fn native_capture_frame_copy(
  host : Int32,
  window : Int32,
  output : FixedArray[Byte],
  capacity : Int32,
) -> Int32 = "gpui_capture_frame_copy_v1"

///|
#borrow(metrics)
extern "C" fn native_frame_metrics(
  host : Int32,
  window : Int32,
  metrics : FixedArray[Double],
) -> Int32 = "gpui_test_frame_metrics_v1"

///|
#borrow(output)
extern "C" fn native_frame_copy(
  host : Int32,
  window : Int32,
  output : FixedArray[Byte],
  capacity : Int32,
) -> Int32 = "gpui_test_frame_copy_v1"

///|
extern "C" fn native_dispatch(host : Int32, timeout : Int32) -> Int32 = "gpui_dispatch"

///|
#borrow(event, text)
extern "C" fn native_next_v2(
  abi : Int32,
  host : Int32,
  event : FixedArray[Double],
  event_capacity : Int32,
  text : Bytes,
  text_capacity : Int32,
) -> Int32 = "gpui_next_v2"

///|
extern "C" fn native_direct_keyboard_text_mode(
  host : Int32,
  window : Int32,
  enabled : Int32,
) -> Int32 = "gpui_direct_keyboard_text_mode"

///|
extern "C" fn native_direct_keyboard_text_epoch(
  host : Int32,
  window : Int32,
) -> Int32 = "gpui_direct_keyboard_text_epoch"

///|
extern "C" fn native_direct_keyboard_text_active(host : Int32) -> Int32 = "gpui_direct_keyboard_text_active"

///|
#borrow(data)
extern "C" fn native_present(
  host : Int32,
  window : Int32,
  data : FixedArray[Double],
  length : Int32,
) -> Int32 = "gpui_present"

///|
#borrow(data, text)
extern "C" fn native_present_mixed(
  abi : Int32,
  host : Int32,
  window : Int32,
  data : FixedArray[Double],
  length : Int32,
  text : Bytes,
  text_length : Int32,
) -> Int32 = "gpui_present_v2"

///|
#borrow(data, text)
extern "C" fn native_present_origin(
  abi : Int32,
  host : Int32,
  window : Int32,
  data : FixedArray[Double],
  length : Int32,
  text : Bytes,
  text_length : Int32,
) -> Int32 = "gpui_present_v3"

///|
#borrow(data, text)
extern "C" fn native_present_shape(
  abi : Int32,
  host : Int32,
  window : Int32,
  data : FixedArray[Double],
  length : Int32,
  text : Bytes,
  text_length : Int32,
) -> Int32 = "gpui_present_v4"

///|
#borrow(data, text)
extern "C" fn native_present_image(
  abi : Int32,
  host : Int32,
  window : Int32,
  data : FixedArray[Double],
  length : Int32,
  text : Bytes,
  text_length : Int32,
) -> Int32 = "gpui_present_v5"

///|
#borrow(data, text)
extern "C" fn native_present_styled_text(
  abi : Int32,
  host : Int32,
  window : Int32,
  data : FixedArray[Double],
  length : Int32,
  text : Bytes,
  text_length : Int32,
) -> Int32 = "gpui_present_v6"

///|
#borrow(data, text)
extern "C" fn native_present_capture_styled_text(
  abi : Int32,
  host : Int32,
  window : Int32,
  data : FixedArray[Double],
  length : Int32,
  text : Bytes,
  text_length : Int32,
) -> Int32 = "gpui_present_capture_v6"

///|
#borrow(rgba)
extern "C" fn native_upload_image(
  host : Int32,
  resource_id_lo : Int32,
  resource_id_hi : Int32,
  frame_index : Int32,
  width : Int32,
  height : Int32,
  rgba : Bytes,
  length : Int32,
) -> Int32 = "gpui_upload_image_v1"

///|
extern "C" fn native_release_image(
  host : Int32,
  resource_id_lo : Int32,
  resource_id_hi : Int32,
) -> Int32 = "gpui_release_image_v1"

///|
extern "C" fn native_recover(host : Int32, window : Int32) -> Int32 = "gpui_recover"

///|
#borrow(text)
extern "C" fn native_write_clipboard(
  host : Int32,
  text : Bytes,
  length : Int32,
) -> Int32 = "gpui_write_clipboard"

///|
extern "C" fn native_read_clipboard(host : Int32) -> Int32 = "gpui_read_clipboard"

///|
extern "C" fn native_clipboard_length(host : Int32) -> Int32 = "gpui_clipboard_length"

///|
#borrow(bytes)
extern "C" fn native_clipboard_copy(
  host : Int32,
  bytes : Bytes,
  capacity : Int32,
) -> Int32 = "gpui_clipboard_copy"

///|
extern "C" fn native_set_cursor(host : Int32, cursor : Int32) -> Int32 = "gpui_set_cursor"

///|
extern "C" fn native_capability(host : Int32, capability : Int32) -> Int32 = "gpui_capability"

///|
fn backend_error(
  status : Int32,
  operation : String,
) -> @diagnostics.FrameworkError {
  let code = match status {
    1 => @diagnostics.UnsupportedCapability
    3 => @diagnostics.InvalidInput
    4 => @diagnostics.StaleHandle
    5 => @diagnostics.Busy
    6 => @diagnostics.HostStopping
    7 => @diagnostics.WrongThread
    8 => @diagnostics.ResourceExhausted
    9 => @diagnostics.SurfaceLost
    10 => @diagnostics.DeviceLost
    _ => @diagnostics.NativeFailure
  }
  @diagnostics.FrameworkError::new(
    code,
    operation,
    backend="ubuntu-wayland",
    subsystem="native",
  )
}

///|
fn outcome(
  status : Int32,
  operation : String,
) -> Result[Unit, @diagnostics.FrameworkError] {
  if status == 0 {
    Ok(())
  } else {
    Err(backend_error(status, operation))
  }
}

///|
/// Requires a nonempty WAYLAND_DISPLAY or WAYLAND_SOCKET connection hint.
/// Explicit nested connections do not depend on XDG_SESSION_TYPE. Missing
/// connection hints or protocols return UnsupportedCapability.
pub fn Host::start() -> Result[Host, @diagnostics.FrameworkError] {
  let token = native_start(1)
  if token > 0 {
    Ok({ token, stopped: false, })
  } else {
    Err(backend_error(-token, "start"))
  }
}

///|
pub fn Host::state(self : Host) -> HostState {
  if self.stopped {
    Stopped
  } else {
    match native_state(self.token) {
      0 => Running
      1 => Quiescing
      _ => Stopped
    }
  }
}

///|
/// Check that this live Host belongs to the calling UI-owner thread.
/// The native check has no side effect and does not marshal work.
pub fn Host::assert_owner_thread(
  self : Host,
) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(native_owner_thread_check(self.token), "assert_owner_thread")
}

///|
pub fn Host::wake(self : Host) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(native_wake(self.token), "wake")
}

///|
pub fn Host::request_exit(
  self : Host,
) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(native_exit(self.token), "request_exit")
}

///|
pub fn Host::stop(self : Host) -> Result[Unit, @diagnostics.FrameworkError] {
  if self.stopped {
    Ok(())
  } else {
    match outcome(native_stop(self.token), "stop") {
      Ok(_) => {
        self.stopped = true
        Ok(())
      }
      Err(error) => Err(error)
    }
  }
}

///|
/// Upload or replace RGBA8 straight-alpha pixel data for an image resource
/// frame. Pixels are copied on ingress and retained across renderer recovery
/// until released or the host stops.
pub fn Host::upload_image(
  self : Host,
  resource_id : UInt64,
  frame_index : Int32,
  width : Int32,
  height : Int32,
  rgba : Bytes,
) -> Result[Unit, @diagnostics.FrameworkError] {
  if frame_index < 0 ||
    frame_index >= 256 ||
    width < 1 ||
    width > 16384 ||
    height < 1 ||
    height > 16384 {
    return Err(backend_error(3, "upload_image"))
  }
  let expected = width.to_int64() * height.to_int64() * 4L
  if expected > 67108864L {
    return Err(backend_error(8, "upload_image"))
  }
  if rgba.length().to_int64() != expected {
    return Err(backend_error(3, "upload_image"))
  }
  let lo = (resource_id & 0xFFFFFFFFUL).to_int()
  let hi = ((resource_id >> 32) & 0xFFFFFFFFUL).to_int()
  outcome(
    native_upload_image(
      self.token,
      lo,
      hi,
      frame_index,
      width,
      height,
      rgba,
      rgba.length(),
    ),
    "upload_image",
  )
}

///|
/// Release all uploaded frames for an image resource ID on this host.
pub fn Host::release_image(
  self : Host,
  resource_id : UInt64,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let lo = (resource_id & 0xFFFFFFFFUL).to_int()
  let hi = ((resource_id >> 32) & 0xFFFFFFFFUL).to_int()
  outcome(native_release_image(self.token, lo, hi), "release_image")
}

///|
pub fn Host::create_window(
  self : Host,
  width : Int32,
  height : Int32,
  title : String,
  visible~ : Bool = true,
) -> Result[@platform.WindowId, @diagnostics.FrameworkError] {
  let bytes = @utf8.encode(title)
  let id = native_create_v2(
    self.token,
    width,
    height,
    bytes,
    bytes.length(),
    if visible {
      1
    } else {
      0
    },
  )
  if id > 0 {
    Ok(@platform.WindowId::new(id.to_int64()))
  } else {
    Err(backend_error(-id, "create_window"))
  }
}

///|
pub fn Host::set_visible(
  self : Host,
  window : @platform.WindowId,
  visible : Bool,
) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(
    native_set_visible(
      self.token,
      window.value().to_int(),
      if visible {
        1
      } else {
        0
      },
    ),
    "set_visible",
  )
}

///|
pub fn Host::destroy_window(
  self : Host,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(native_destroy(self.token, window.value().to_int()), "destroy_window")
}

///|
pub fn Host::set_title(
  self : Host,
  window : @platform.WindowId,
  title : String,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let bytes = @utf8.encode(title)
  outcome(
    native_title(self.token, window.value().to_int(), bytes, bytes.length()),
    "set_title",
  )
}

///|
pub fn Host::set_size(
  self : Host,
  window : @platform.WindowId,
  width : Int32,
  height : Int32,
) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(
    native_size(self.token, window.value().to_int(), width, height),
    "set_size",
  )
}

///|
pub fn Host::window_metrics(
  self : Host,
  window : @platform.WindowId,
) -> Result[(Double, Double, Double), @diagnostics.FrameworkError] {
  let metrics = FixedArray::make(3, 0.0)
  match
    outcome(
      native_metrics(self.token, window.value().to_int(), metrics),
      "window_metrics",
    ) {
    Err(error) => Err(error)
    Ok(_) => Ok((metrics[0], metrics[1], metrics[2]))
  }
}

///|
/// Explicit renderer recreation. Automatic timed recovery remains a later gate.
pub fn Host::recover_renderer(
  self : Host,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(
    native_recover(self.token, window.value().to_int()),
    "recover_renderer",
  )
}

///|
fn modifiers(bits : Int32) -> @primitives.Modifiers {
  @primitives.Modifiers::new(
    shift=(bits & 1) != 0,
    control=(bits & 2) != 0,
    alt=(bits & 4) != 0,
    meta=(bits & 8) != 0,
  )
}

///|
fn key(symbol : Int32, scalar : Int32) -> @primitives.Key? {
  match symbol {
    0xff0d | 0xff8d => Some(@primitives.Enter)
    0xff1b => Some(@primitives.Escape)
    0xff08 => Some(@primitives.Backspace)
    0xffff => Some(@primitives.Delete)
    0xff09 | 0xfe20 => Some(@primitives.Tab)
    0x20 => Some(@primitives.Space)
    0xff51 => Some(@primitives.ArrowLeft)
    0xff52 => Some(@primitives.ArrowUp)
    0xff53 => Some(@primitives.ArrowRight)
    0xff54 => Some(@primitives.ArrowDown)
    0xff50 => Some(@primitives.Home)
    0xff57 => Some(@primitives.End)
    0xff55 => Some(@primitives.PageUp)
    0xff56 => Some(@primitives.PageDown)
    _ =>
      if scalar >= 32 &&
        scalar <= 0x10ffff &&
        !(scalar >= 0xd800 && scalar <= 0xdfff) {
        Some(@primitives.Character(scalar.unsafe_to_char().to_string()))
      } else {
        None
      }
  }
}

///|
fn decode_event(data : FixedArray[Double]) -> @platform.EventKind? {
  let detail = data[8].to_int()
  let mods = modifiers(data[9].to_int())
  match data[0].to_int() {
    1 => Some(@platform.Resized(width=data[4], height=data[5]))
    2 => Some(@platform.ScaleChanged)
    3 => Some(@platform.CloseRequested)
    4 => Some(@platform.Destroyed)
    5 => Some(@platform.FrameCompleted)
    6 => Some(@platform.FocusChanged(detail != 0))
    7 | 8 | 9 =>
      match @primitives.Point::new(data[6], data[7]) {
        Err(_) => None
        Ok(position) => {
          let button = match detail {
            0 => @primitives.Primary
            1 => @primitives.Secondary
            2 => @primitives.Middle
            3 => @primitives.Back
            _ => @primitives.Forward
          }
          let input = match data[0].to_int() {
            7 => @primitives.PointerMoved(position~)
            8 =>
              @primitives.PointerButtonPressed(
                position~,
                button~,
                modifiers=mods,
              )
            _ =>
              @primitives.PointerButtonReleased(
                position~,
                button~,
                modifiers=mods,
              )
          }
          Some(@platform.Input(input))
        }
      }
    10 => {
      let delta = if detail == 0 {
        @primitives.Point::new(0.0, data[4])
      } else {
        @primitives.Point::new(data[4], 0.0)
      }
      match (@primitives.Point::new(data[6], data[7]), delta) {
        (Ok(position), Ok(delta)) =>
          Some(
            @platform.Input(
              @primitives.Scroll(position~, delta~, modifiers=mods),
            ),
          )
        _ => None
      }
    }
    11 | 12 =>
      match key(detail, data[6].to_int()) {
        None => None
        Some(key) =>
          Some(
            @platform.Input(
              if data[0] == 11.0 {
                @primitives.KeyPressed(
                  key~,
                  modifiers=mods,
                  repeat=data[7] == 1.0,
                )
              } else {
                @primitives.KeyReleased(key~, modifiers=mods)
              },
            ),
          )
      }
    14 => Some(@platform.VisibilityChanged(detail != 0))
    _ => None
  }
}

///|
const DIRECT_TEXT_ABI : Int32 = 2

///|
const DIRECT_TEXT_MAX_BYTES : Int32 = 128

///|
fn native_text_decode_error(
  code : @diagnostics.ErrorCode,
  operation : String,
  message : String,
) -> @diagnostics.FrameworkError {
  @diagnostics.FrameworkError::new(
    code,
    operation,
    backend="ubuntu-wayland",
    subsystem="native",
    message~,
  )
}

///|
fn exact_i32(value : Double) -> Bool {
  !value.is_nan() &&
  !value.is_inf() &&
  value >= -2147483648.0 &&
  value <= 2147483647.0 &&
  value.to_int().to_double() == value
}

///|
const OUTPUT_SNAPSHOT_ABI : Int32 = 1

///|
const OUTPUT_CAPACITY : Int32 = 16

///|
const OUTPUT_INFO_FIELDS : Int32 = 12

///|
fn output_snapshot_decode_error(
  message : String,
) -> @diagnostics.FrameworkError {
  native_text_decode_error(
    @diagnostics.ConversionFailed,
    "display_snapshot",
    message,
  )
}

///|
/// Decode copied records. Native storage is never retained; malformed records
/// fail closed instead of exposing partial metadata.
fn decode_output_snapshot(
  records : FixedArray[Double],
  count : Int32,
) -> Result[Array[OutputInfo], @diagnostics.FrameworkError] {
  if count < 0 ||
    count > OUTPUT_CAPACITY ||
    records.length() != OUTPUT_CAPACITY * OUTPUT_INFO_FIELDS {
    return Err(output_snapshot_decode_error("invalid output snapshot length"))
  }
  let outputs : Array[OutputInfo] = []
  for index = 0; index < count; index = index + 1 {
    let base = index * OUTPUT_INFO_FIELDS
    let mut all_integral = true
    for field = 0; field < OUTPUT_INFO_FIELDS; field = field + 1 {
      if !exact_i32(records[base + field]) {
        all_integral = false
      }
    }
    if !all_integral {
      return Err(output_snapshot_decode_error("non-integer output field"))
    }
    let ready = records[base] == 1.0
    let geometry = records[base + 1] == 1.0
    let current_mode = records[base + 2] == 1.0
    let scale = records[base + 3].to_int()
    let physical_width = records[base + 4].to_int()
    let physical_height = records[base + 5].to_int()
    let subpixel = records[base + 6].to_int()
    let transform = records[base + 7].to_int()
    let mode_width = records[base + 8].to_int()
    let mode_height = records[base + 9].to_int()
    let refresh = records[base + 10].to_int()
    let entered = records[base + 11] == 1.0
    if records[base] < 0.0 ||
      records[base] > 1.0 ||
      records[base + 1] < 0.0 ||
      records[base + 1] > 1.0 ||
      records[base + 2] < 0.0 ||
      records[base + 2] > 1.0 ||
      records[base + 11] < 0.0 ||
      records[base + 11] > 1.0 ||
      scale < 1 ||
      physical_width < 0 ||
      physical_height < 0 ||
      subpixel < 0 ||
      mode_width < 0 ||
      mode_height < 0 ||
      refresh < 0 ||
      (
        !geometry &&
        (
          physical_width != 0 ||
          physical_height != 0 ||
          subpixel != 0 ||
          transform != 0
        )
      ) ||
      (!current_mode && (mode_width != 0 || mode_height != 0 || refresh != 0)) ||
      (current_mode && (mode_width <= 0 || mode_height <= 0)) ||
      (!ready && (geometry || current_mode || scale != 1)) {
      return Err(output_snapshot_decode_error("inconsistent output metadata"))
    }
    outputs.push(OutputInfo::{
      is_ready: ready,
      has_geometry: geometry,
      has_current_mode: current_mode,
      scale,
      physical_width_mm: physical_width,
      physical_height_mm: physical_height,
      subpixel,
      transform,
      mode_width_px: mode_width,
      mode_height_px: mode_height,
      refresh_millihz: refresh,
      is_entered: entered,
    })
  }
  Ok(outputs)
}

///|
/// Returns copied, committed metadata for each currently bound Wayland output.
/// The bounded list has no durable ordering or cross-call identity; Wayland
/// global names and protocol proxies are intentionally private.
pub fn Host::display_snapshot(
  self : Host,
) -> Result[Array[OutputInfo], @diagnostics.FrameworkError] {
  let records = FixedArray::make(OUTPUT_CAPACITY * OUTPUT_INFO_FIELDS, 0.0)
  let count = native_output_snapshot(
    OUTPUT_SNAPSHOT_ABI,
    self.token,
    records,
    records.length(),
  )
  if count < 0 {
    return Err(backend_error(-count, "display_snapshot"))
  }
  decode_output_snapshot(records, count)
}

///|
/// Strictly copies and decodes only the bytes reported by a native text event.
/// The native array is borrowed storage and is never exposed to callers.
fn decode_direct_text_event(
  data : FixedArray[Double],
  text : Bytes,
  operation : String,
) -> Result[@platform.EventKind, @diagnostics.FrameworkError] {
  if !exact_i32(data[0]) || data[0] != 13.0 {
    return Err(
      native_text_decode_error(
        @diagnostics.InvalidInput,
        operation,
        "invalid direct text event tag",
      ),
    )
  }
  let length_value = data[8]
  if length_value.is_nan() ||
    length_value.is_inf() ||
    length_value < 1.0 ||
    length_value > DIRECT_TEXT_MAX_BYTES.to_double() ||
    !exact_i32(length_value) {
    return Err(
      native_text_decode_error(
        @diagnostics.InvalidInput,
        operation,
        "invalid direct text byte length",
      ),
    )
  }
  let length = length_value.to_int()
  if text.length() < length {
    return Err(
      native_text_decode_error(
        @diagnostics.InvalidInput,
        operation,
        "direct text buffer is shorter than its reported length",
      ),
    )
  }
  if !exact_i32(data[1]) ||
    data[1] < 1.0 ||
    !exact_i32(data[2]) ||
    data[2] < 1.0 ||
    !exact_i32(data[9]) ||
    data[9] < 0.0 ||
    data[9] > 15.0 ||
    data[3].is_nan() ||
    data[3].is_inf() ||
    data[3] <= 0.0 ||
    data[6] != 0.0 ||
    data[7] != 0.0 {
    return Err(
      native_text_decode_error(
        @diagnostics.InvalidInput,
        operation,
        "invalid direct text event fields",
      ),
    )
  }
  let exact_bytes = Bytes::makei(length, index => text[index])
  try @utf8.decode(exact_bytes) catch {
    _ =>
      Err(
        native_text_decode_error(
          @diagnostics.ConversionFailed,
          operation,
          "direct text event is not valid UTF-8",
        ),
      )
  } noraise {
    value => Ok(@platform.Input(@primitives.TextInput(text=value)))
  }
}

///|
/// V2 preserves legacy records and validates the key repeat flag. Malformed text records
/// are errors rather than silently disappearing from incremental or batch IO.
fn decode_v2_event(
  data : FixedArray[Double],
  text : Bytes,
  operation : String,
) -> Result[@platform.EventKind?, @diagnostics.FrameworkError] {
  if !exact_i32(data[0]) {
    return Err(
      native_text_decode_error(
        @diagnostics.InvalidInput,
        operation,
        "event tag is not a finite integer",
      ),
    )
  }
  if (data[0] == 11.0 && data[7] != 0.0 && data[7] != 1.0) ||
    (data[0] == 12.0 && data[7] != 0.0) {
    return Err(
      native_text_decode_error(
        @diagnostics.InvalidInput,
        operation,
        "invalid key repeat flag",
      ),
    )
  }
  if data[0] == 13.0 {
    match decode_direct_text_event(data, text, operation) {
      Err(error) => Err(error)
      Ok(kind) => Ok(Some(kind))
    }
  } else if data[0] == 11.0 || data[0] == 12.0 {
    // Modifier/function keysyms have no portable Key value. Only a valid
    // native key record may be ignored; malformed records still fail closed.
    if !exact_i32(data[1]) ||
      data[1] < 1.0 ||
      !exact_i32(data[2]) ||
      data[2] < 1.0 ||
      data[3].is_nan() ||
      data[3].is_inf() ||
      data[3] <= 0.0 ||
      !exact_i32(data[6]) ||
      data[6] < 0.0 ||
      data[6] > 0x10ffff ||
      (data[6] >= 0xd800 && data[6] <= 0xdfff) ||
      !exact_i32(data[8]) ||
      data[8] < 0.0 ||
      data[8] > 0x1fffffff ||
      !exact_i32(data[9]) ||
      data[9] < 0.0 ||
      data[9] > 15.0 {
      return Err(
        native_text_decode_error(
          @diagnostics.InvalidInput,
          operation,
          "invalid native key event fields",
        ),
      )
    }
    Ok(decode_event(data))
  } else if data[0] == 14.0 {
    if !exact_i32(data[1]) ||
      data[1] < 1.0 ||
      !exact_i32(data[2]) ||
      data[2] < 1.0 ||
      data[3].is_nan() ||
      data[3].is_inf() ||
      data[3] <= 0.0 ||
      data[6] != 0.0 ||
      data[7] != 0.0 ||
      (data[8] != 0.0 && data[8] != 1.0) ||
      !exact_i32(data[9]) ||
      data[9] < 0.0 ||
      data[9] > 15.0 {
      return Err(
        native_text_decode_error(
          @diagnostics.InvalidInput,
          operation,
          "invalid visibility event fields",
        ),
      )
    }
    Ok(Some(@platform.VisibilityChanged(data[8] != 0.0)))
  } else {
    match decode_event(data) {
      Some(kind) => Ok(Some(kind))
      None =>
        Err(
          native_text_decode_error(
            @diagnostics.InvalidInput,
            operation,
            "invalid or unknown native event record",
          ),
        )
    }
  }
}

///|
fn make_event(
  buffer : FixedArray[Double],
  kind : @platform.EventKind,
) -> @platform.Event {
  @platform.Event::new(
    @platform.WindowId::new(buffer[1].to_int().to_int64()),
    buffer[2].to_int().to_int64(),
    buffer[3],
    kind,
  )
}

///|
fn active_direct_text_dispatch_gate(
  active : Int32,
) -> Result[Unit, @diagnostics.FrameworkError] {
  if active < 0 {
    Err(backend_error(-active, "dispatch"))
  } else if active == 1 {
    Err(backend_error(1, "dispatch"))
  } else if active == 0 {
    Ok(())
  } else {
    Err(backend_error(3, "dispatch"))
  }
}

///|
fn direct_text_capability_outcome(
  status : Int32,
) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(status, "require_capability")
}

///|
fn next_event_from_native(
  read : (FixedArray[Double], FixedArray[Byte]) -> Int32,
  dispatch : (Int32) -> Int32,
  timeout_ms : Int32,
) -> Result[@platform.Event?, @diagnostics.FrameworkError] {
  let buffer = FixedArray::make(10, 0.0)
  let text_buffer = FixedArray::make(DIRECT_TEXT_MAX_BYTES, (0).to_byte())
  let text = text_buffer.unsafe_reinterpret_as_bytes()
  let mut dispatched = false
  while true {
    let status = read(buffer, text_buffer)
    if status < 0 {
      return Err(backend_error(-status, "next_event"))
    } else if status == 0 {
      if dispatched {
        return Ok(None)
      }
      // One native dispatch budget per call, even after ignored key records.
      dispatched = true
      match outcome(dispatch(timeout_ms), "next_event") {
        Err(error) => return Err(error)
        Ok(_) => ()
      }
    } else if status != 1 {
      return Err(backend_error(3, "next_event"))
    } else {
      match decode_v2_event(buffer, text, "next_event") {
        Err(error) => return Err(error)
        Ok(None) => continue
        Ok(Some(kind)) => return Ok(Some(make_event(buffer, kind)))
      }
    }
  } nobreak {
    Ok(None)
  }
}

///|
pub fn Host::next_event(
  self : Host,
  timeout_ms~ : Int32 = 16,
) -> Result[@platform.Event?, @diagnostics.FrameworkError] {
  let composition = native_text_composition_active(self.token)
  if composition < 0 {
    return Err(backend_error(-composition, "next_event"))
  }
  if composition != 0 {
    return match self.read_editor_event(timeout_ms~) {
      Ok(Some(Platform(event))) => Ok(Some(event))
      Ok(None) => Ok(None)
      Ok(Some(TextSession(_, _))) => Err(backend_error(3, "next_event"))
      Err(error) => Err(error)
    }
  }
  next_event_from_native(
    (buffer, text) => {
      native_next_v2(
        DIRECT_TEXT_ABI,
        self.token,
        buffer,
        buffer.length(),
        text.unsafe_reinterpret_as_bytes(),
        text.length(),
      )
    },
    timeout => native_dispatch(self.token, timeout),
    timeout_ms,
  )
}

///|
pub fn Host::dispatch(
  self : Host,
  timeout_ms : Int32,
) -> Result[Array[@platform.Event], @diagnostics.FrameworkError] {
  match
    active_direct_text_dispatch_gate(
      native_direct_keyboard_text_active(self.token),
    ) {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  match outcome(native_dispatch(self.token, timeout_ms), "dispatch") {
    Err(error) => Err(error)
    Ok(_) => {
      let events : Array[@platform.Event] = []
      let buffer = FixedArray::make(10, 0.0)
      let text = Bytes::makei(DIRECT_TEXT_MAX_BYTES, _ => (0).to_byte())
      let mut status = native_next_v2(
        DIRECT_TEXT_ABI,
        self.token,
        buffer,
        buffer.length(),
        text,
        text.length(),
      )
      while status == 1 {
        match decode_v2_event(buffer, text, "dispatch") {
          Err(error) => return Err(error)
          Ok(None) => ()
          Ok(Some(kind)) => events.push(make_event(buffer, kind))
        }
        status = native_next_v2(
          DIRECT_TEXT_ABI,
          self.token,
          buffer,
          buffer.length(),
          text,
          text.length(),
        )
      }
      if status < 0 {
        Err(backend_error(-status, "dispatch"))
      } else if status != 0 {
        Err(backend_error(3, "dispatch"))
      } else {
        Ok(events)
      }
    }
  }
}

///|
/// Flatten only the supported immutable v1 subset; intersect clips in logical
/// viewport coordinates. No MoonBit buffer is retained by native code.
fn frame_data(
  snapshot : @scene.SceneSnapshot,
) -> Result[FixedArray[Double], @diagnostics.FrameworkError] {
  // Enhanced and image paint are unsupported by the legacy native ABI.
  // Preflight the complete scene before classifying text, allocating records,
  // or calling FFI.
  let snapshot = match snapshot.legacy_v1_subset() {
    Ok(legacy) => legacy
    Err(_) => return Err(backend_error(1, "present"))
  }
  if snapshot.schema_version() != 1 || snapshot.resources().length() != 0 {
    return Err(backend_error(1, "present"))
  }
  let viewport = snapshot.viewport()
  let items = snapshot.items()
  if items.length() > 100000 {
    return Err(backend_error(8, "present"))
  }
  let data = FixedArray::make(5 + items.length() * 19, 0.0)
  data[0] = viewport.left()
  data[1] = viewport.top()
  data[2] = viewport.size().width()
  data[3] = viewport.size().height()
  data[4] = snapshot.scale()
  let chains = snapshot.clip_chains()
  for index = 0; index < items.length(); index = index + 1 {
    match items[index] {
      @scene.PaintItem(..) | @scene.ImageItem(..) =>
        return Err(backend_error(1, "present"))
      @scene.TextItem(..)
      | @scene.TextRunItem(..)
      | @scene.StyledTextRunItem(..) => return Err(backend_error(1, "present"))
      @scene.QuadItem(bounds~, color~, transform~, opacity~, clip_chain_id~, ..) => {
        let mut clip = Some(viewport)
        if clip_chain_id is Some(id) {
          for chain in chains {
            if chain.id() == id {
              for rect in chain.rects() {
                clip = match clip {
                  Some(current) => current.intersection(rect)
                  None => None
                }
              }
            }
          }
        }
        let offset = 5 + index * 19
        data[offset] = bounds.left()
        data[offset + 1] = bounds.top()
        data[offset + 2] = bounds.size().width()
        data[offset + 3] = bounds.size().height()
        data[offset + 4] = color.red().to_double()
        data[offset + 5] = color.green().to_double()
        data[offset + 6] = color.blue().to_double()
        data[offset + 7] = color.alpha().to_double()
        data[offset + 8] = transform.a()
        data[offset + 9] = transform.b()
        data[offset + 10] = transform.c()
        data[offset + 11] = transform.d()
        data[offset + 12] = transform.tx()
        data[offset + 13] = transform.ty()
        data[offset + 14] = opacity
        if clip is Some(rect) {
          data[offset + 15] = rect.left()
          data[offset + 16] = rect.top()
          data[offset + 17] = rect.size().width()
          data[offset + 18] = rect.size().height()
        }
      }
    }
  }
  Ok(data)
}

///|
priv struct MixedFrame {
  abi : Int32
  data : FixedArray[Double]
  text : Bytes
}

///|
fn clamp_unit(value : Double) -> Double {
  if value < 0.0 {
    0.0
  } else if value > 1.0 {
    1.0
  } else {
    value
  }
}

///|
/// Preflight the complete scene before classifying text, allocating records,
/// or calling FFI. Rejects unsupported paint/resource items atomically.
fn preflight_supported_scene(
  snapshot : @scene.SceneSnapshot,
) -> Result[(Bool, Bool, Bool, Bool, Bool), @diagnostics.FrameworkError] {
  if snapshot.schema_version() != 1 {
    return Err(backend_error(1, "present"))
  }
  let resources = snapshot.resources()
  for resource in resources {
    if resource.image_data() is None {
      return Err(backend_error(1, "present"))
    }
  }
  let mut has_text = false
  let mut has_origin = false
  let mut has_shape = false
  let mut has_image = false
  let mut has_styled_text = false
  for item in snapshot.items() {
    match item {
      @scene.ImageItem(resource_id~, frame_index~, ..) => {
        let mut found = false
        for resource in resources {
          if resource.id() == resource_id {
            match resource.image_data() {
              Some(data) =>
                if frame_index >= 0 && frame_index < data.frame_count() {
                  found = true
                }
              None => ()
            }
          }
        }
        if !found {
          return Err(backend_error(3, "present"))
        }
        has_image = true
      }
      @scene.PaintItem(shape~, fill~, ..) =>
        match (shape, fill) {
          (
            @scene.RoundedQuad(..)
            | @scene.RoundedBorder(..),
            @scene.FloatSolid(_),
          ) => {
            match shape.validate() {
              Ok(_) => ()
              Err(_) => return Err(backend_error(3, "present"))
            }
            match fill.validate() {
              Ok(_) => ()
              Err(_) => return Err(backend_error(3, "present"))
            }
            has_shape = true
          }
          _ => return Err(backend_error(1, "present"))
        }
      @scene.TextItem(..) => has_text = true
      @scene.TextRunItem(..) => {
        has_text = true
        has_origin = true
      }
      @scene.StyledTextRunItem(font_family~, font_weight~, ..) => {
        if font_family.length() == 0 || font_weight < 1 || font_weight > 1000 {
          return Err(backend_error(3, "present"))
        }
        has_text = true
        has_origin = true
        has_styled_text = true
      }
      @scene.QuadItem(..) => ()
    }
  }
  Ok((has_text, has_origin, has_shape, has_image, has_styled_text))
}

///|
fn write_record_common(
  data : FixedArray[Double],
  offset : Int32,
  viewport : @primitives.Rect,
  chains : Array[@scene.ClipChain],
  bounds : @primitives.Rect,
  red : Double,
  green : Double,
  blue : Double,
  alpha : Double,
  transform : @scene.AffineTransform,
  opacity : Double,
  clip_chain_id : Int32?,
) -> Unit {
  let mut clip = Some(viewport)
  if clip_chain_id is Some(id) {
    for chain in chains {
      if chain.id() == id {
        for rect in chain.rects() {
          clip = match clip {
            Some(current) => current.intersection(rect)
            None => None
          }
        }
      }
    }
  }
  data[offset + 1] = bounds.left()
  data[offset + 2] = bounds.top()
  data[offset + 3] = bounds.size().width()
  data[offset + 4] = bounds.size().height()
  data[offset + 5] = red
  data[offset + 6] = green
  data[offset + 7] = blue
  data[offset + 8] = alpha
  data[offset + 9] = transform.a()
  data[offset + 10] = transform.b()
  data[offset + 11] = transform.c()
  data[offset + 12] = transform.d()
  data[offset + 13] = transform.tx()
  data[offset + 14] = transform.ty()
  data[offset + 15] = opacity
  if clip is Some(rect) {
    data[offset + 16] = rect.left()
    data[offset + 17] = rect.top()
    data[offset + 18] = rect.size().width()
    data[offset + 19] = rect.size().height()
  }
}

///|
/// Private v2/v3/v4/v5/v6 records preserve ordered items and separately borrow
/// one UTF-8 blob. Local text clipping, SDF rounded shapes, RGBA8 image quads,
/// and styled text runs are implemented by the native raster path.
fn mixed_frame_data(
  snapshot : @scene.SceneSnapshot,
) -> Result[MixedFrame, @diagnostics.FrameworkError] {
  mixed_frame_data_with_stride(snapshot, false)
}

///|
fn mixed_frame_data_with_stride(
  snapshot : @scene.SceneSnapshot,
  force_v6 : Bool,
) -> Result[MixedFrame, @diagnostics.FrameworkError] {
  let (_, has_origin, has_shape, has_image, has_styled_text) = match
    preflight_supported_scene(snapshot) {
    Ok(flags) => flags
    Err(error) => return Err(error)
  }
  let viewport = snapshot.viewport()
  let items = snapshot.items()
  if items.length() > 100000 {
    return Err(backend_error(8, "present"))
  }
  let stride = if force_v6 || has_styled_text {
    37
  } else if has_image {
    34
  } else if has_shape {
    27
  } else if has_origin {
    25
  } else {
    23
  }
  let data = FixedArray::make(5 + items.length() * stride, 0.0)
  data[0] = viewport.left()
  data[1] = viewport.top()
  data[2] = viewport.size().width()
  data[3] = viewport.size().height()
  data[4] = snapshot.scale()
  let blob : Array[Byte] = []
  let chains = snapshot.clip_chains()
  let mut text_count = 0
  for index = 0; index < items.length(); index = index + 1 {
    let offset = 5 + index * stride
    match items[index] {
      @scene.ImageItem(
        resource_id~,
        frame_index~,
        bounds~,
        image_bounds~,
        transform~,
        opacity~,
        clip_chain_id~,
        ..
      ) => {
        data[offset] = 5.0
        let bw = bounds.size().width()
        let bh = bounds.size().height()
        let (draw_rect, u0, v0, u1, v1) = if bw > 0.0 && bh > 0.0 {
          match bounds.intersection(image_bounds) {
            Some(draw) =>
              if draw.size().width() > 0.0 && draw.size().height() > 0.0 {
                let ru0 = clamp_unit((draw.left() - bounds.left()) / bw)
                let rv0 = clamp_unit((draw.top() - bounds.top()) / bh)
                let ru1 = clamp_unit((draw.right() - bounds.left()) / bw)
                let rv1 = clamp_unit((draw.bottom() - bounds.top()) / bh)
                (
                  draw,
                  ru0,
                  rv0,
                  if ru1 < ru0 {
                    ru0
                  } else {
                    ru1
                  },
                  if rv1 < rv0 {
                    rv0
                  } else {
                    rv1
                  },
                )
              } else {
                (
                  @primitives.Rect::new(bounds.left(), bounds.top(), 0.0, 0.0).unwrap(),
                  0.0,
                  0.0,
                  0.0,
                  0.0,
                )
              }
            None =>
              (
                @primitives.Rect::new(bounds.left(), bounds.top(), 0.0, 0.0).unwrap(),
                0.0,
                0.0,
                0.0,
                0.0,
              )
          }
        } else {
          (
            @primitives.Rect::new(bounds.left(), bounds.top(), 0.0, 0.0).unwrap(),
            0.0,
            0.0,
            0.0,
            0.0,
          )
        }
        write_record_common(
          data, offset, viewport, chains, draw_rect, 255.0, 255.0, 255.0, 255.0,
          transform, opacity, clip_chain_id,
        )
        data[offset + 27] = (resource_id & 0xFFFFFFFFUL).to_double()
        data[offset + 28] = ((resource_id >> 32) & 0xFFFFFFFFUL).to_double()
        data[offset + 29] = frame_index.to_double()
        data[offset + 30] = u0
        data[offset + 31] = v0
        data[offset + 32] = u1
        data[offset + 33] = v1
      }
      @scene.PaintItem(shape~, fill~, transform~, opacity~, clip_chain_id~, ..) =>
        match (shape, fill) {
          (@scene.RoundedQuad(bounds~, radius~), @scene.FloatSolid(color)) => {
            data[offset] = 3.0
            write_record_common(
              data,
              offset,
              viewport,
              chains,
              bounds,
              color.red() * 255.0,
              color.green() * 255.0,
              color.blue() * 255.0,
              color.alpha() * 255.0,
              transform,
              opacity,
              clip_chain_id,
            )
            data[offset + 25] = radius
          }
          (
            @scene.RoundedBorder(bounds~, radius~, border_width~),
            @scene.FloatSolid(color),
          ) => {
            data[offset] = 4.0
            write_record_common(
              data,
              offset,
              viewport,
              chains,
              bounds,
              color.red() * 255.0,
              color.green() * 255.0,
              color.blue() * 255.0,
              color.alpha() * 255.0,
              transform,
              opacity,
              clip_chain_id,
            )
            data[offset + 25] = radius
            data[offset + 26] = border_width
          }
          _ => return Err(backend_error(1, "present"))
        }
      @scene.TextItem(
        bounds~,
        text~,
        font_size~,
        color~,
        transform~,
        opacity~,
        clip_chain_id~,
        ..
      ) => {
        text_count += 1
        if text_count > 4096 {
          return Err(backend_error(8, "present"))
        }
        if font_size > @linux_text.max_font_size_px {
          return Err(backend_error(1, "present"))
        }
        let document = match @text.TextDocument::new(text) {
          Ok(value) => value
          Err(_) => return Err(backend_error(1, "present"))
        }
        let byte_length = match document.utf8_length() {
          Ok(value) => value
          Err(_) => return Err(backend_error(8, "present"))
        }
        if byte_length > @linux_text.max_text_bytes ||
          blob.length() > 1048576 - byte_length {
          return Err(backend_error(8, "present"))
        }
        let bytes = @utf8.encode(document.text())
        if bytes.length() > @linux_text.max_text_bytes ||
          blob.length() > 1048576 - bytes.length() {
          return Err(backend_error(8, "present"))
        }
        data[offset] = 1.0
        data[offset + 20] = blob.length().to_double()
        data[offset + 21] = bytes.length().to_double()
        data[offset + 22] = font_size
        for byte in bytes {
          if byte == b'\x00' {
            return Err(backend_error(1, "present"))
          }
          blob.push(byte)
        }
        write_record_common(
          data,
          offset,
          viewport,
          chains,
          bounds,
          color.red().to_double(),
          color.green().to_double(),
          color.blue().to_double(),
          color.alpha().to_double(),
          transform,
          opacity,
          clip_chain_id,
        )
      }
      @scene.TextRunItem(
        bounds~,
        text_origin~,
        text~,
        font_size~,
        color~,
        transform~,
        opacity~,
        clip_chain_id~,
        ..
      ) => {
        text_count += 1
        if text_count > 4096 {
          return Err(backend_error(8, "present"))
        }
        if font_size > @linux_text.max_font_size_px {
          return Err(backend_error(1, "present"))
        }
        let document = match @text.TextDocument::new(text) {
          Ok(value) => value
          Err(_) => return Err(backend_error(1, "present"))
        }
        let byte_length = match document.utf8_length() {
          Ok(value) => value
          Err(_) => return Err(backend_error(8, "present"))
        }
        if byte_length > @linux_text.max_text_bytes ||
          blob.length() > 1048576 - byte_length {
          return Err(backend_error(8, "present"))
        }
        let bytes = @utf8.encode(document.text())
        if bytes.length() > @linux_text.max_text_bytes ||
          blob.length() > 1048576 - bytes.length() {
          return Err(backend_error(8, "present"))
        }
        data[offset] = 2.0
        data[offset + 20] = blob.length().to_double()
        data[offset + 21] = bytes.length().to_double()
        data[offset + 22] = font_size
        data[offset + 23] = text_origin.x()
        data[offset + 24] = text_origin.y()
        for byte in bytes {
          if byte == b'\x00' {
            return Err(backend_error(1, "present"))
          }
          blob.push(byte)
        }
        write_record_common(
          data,
          offset,
          viewport,
          chains,
          bounds,
          color.red().to_double(),
          color.green().to_double(),
          color.blue().to_double(),
          color.alpha().to_double(),
          transform,
          opacity,
          clip_chain_id,
        )
      }
      @scene.StyledTextRunItem(
        bounds~,
        text_origin~,
        text~,
        font_family~,
        font_size~,
        font_weight~,
        color~,
        transform~,
        opacity~,
        clip_chain_id~,
        ..
      ) => {
        text_count += 1
        if text_count > 4096 {
          return Err(backend_error(8, "present"))
        }
        if font_size > @linux_text.max_font_size_px {
          return Err(backend_error(1, "present"))
        }
        if font_weight < 1 || font_weight > 1000 {
          return Err(backend_error(3, "present"))
        }
        let document = match @text.TextDocument::new(text) {
          Ok(value) => value
          Err(_) => return Err(backend_error(1, "present"))
        }
        let byte_length = match document.utf8_length() {
          Ok(value) => value
          Err(_) => return Err(backend_error(8, "present"))
        }
        let family_bytes = @utf8.encode(font_family)
        if family_bytes.length() == 0 {
          return Err(backend_error(3, "present"))
        }
        if family_bytes.length() > 256 {
          return Err(backend_error(8, "present"))
        }
        if byte_length > @linux_text.max_text_bytes ||
          blob.length() > 1048576 - byte_length - family_bytes.length() {
          return Err(backend_error(8, "present"))
        }
        let bytes = @utf8.encode(document.text())
        if bytes.length() > @linux_text.max_text_bytes ||
          blob.length() > 1048576 - bytes.length() - family_bytes.length() {
          return Err(backend_error(8, "present"))
        }
        data[offset] = 6.0
        data[offset + 20] = blob.length().to_double()
        data[offset + 21] = bytes.length().to_double()
        data[offset + 22] = font_size
        data[offset + 23] = text_origin.x()
        data[offset + 24] = text_origin.y()
        for byte in bytes {
          if byte == b'\x00' {
            return Err(backend_error(1, "present"))
          }
          blob.push(byte)
        }
        data[offset + 34] = blob.length().to_double()
        data[offset + 35] = family_bytes.length().to_double()
        data[offset + 36] = font_weight.to_double()
        for byte in family_bytes {
          if byte == b'\x00' {
            return Err(backend_error(1, "present"))
          }
          blob.push(byte)
        }
        write_record_common(
          data,
          offset,
          viewport,
          chains,
          bounds,
          color.red().to_double(),
          color.green().to_double(),
          color.blue().to_double(),
          color.alpha().to_double(),
          transform,
          opacity,
          clip_chain_id,
        )
      }
      @scene.QuadItem(bounds~, color~, transform~, opacity~, clip_chain_id~, ..) =>
        write_record_common(
          data,
          offset,
          viewport,
          chains,
          bounds,
          color.red().to_double(),
          color.green().to_double(),
          color.blue().to_double(),
          color.alpha().to_double(),
          transform,
          opacity,
          clip_chain_id,
        )
    }
  }
  Ok({
    abi: if force_v6 || has_styled_text {
      6
    } else if has_image {
      5
    } else if has_shape {
      4
    } else if has_origin {
      3
    } else {
      2
    },
    data,
    text: Bytes::from_array(blob),
  })
}

///|
pub fn Host::present(
  self : Host,
  window : @platform.WindowId,
  snapshot : @scene.SceneSnapshot,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let (has_text, _, has_shape, has_image, _) = match
    preflight_supported_scene(snapshot) {
    Ok(flags) => flags
    Err(error) => return Err(error)
  }
  if !has_text && !has_shape && !has_image {
    match frame_data(snapshot) {
      Err(error) => Err(error)
      Ok(data) =>
        outcome(
          native_present(
            self.token,
            window.value().to_int(),
            data,
            data.length(),
          ),
          "present",
        )
    }
  } else {
    if has_text {
      match @linux_text.require_grayscale_raster() {
        Ok(_) => ()
        Err(_) => return Err(backend_error(1, "present"))
      }
    }
    match mixed_frame_data(snapshot) {
      Err(error) => Err(error)
      Ok(frame) => {
        let status = if frame.abi == 6 {
          native_present_styled_text(
            6,
            self.token,
            window.value().to_int(),
            frame.data,
            frame.data.length(),
            frame.text,
            frame.text.length(),
          )
        } else if frame.abi == 5 {
          native_present_image(
            5,
            self.token,
            window.value().to_int(),
            frame.data,
            frame.data.length(),
            frame.text,
            frame.text.length(),
          )
        } else if frame.abi == 4 {
          native_present_shape(
            4,
            self.token,
            window.value().to_int(),
            frame.data,
            frame.data.length(),
            frame.text,
            frame.text.length(),
          )
        } else if frame.abi == 3 {
          native_present_origin(
            3,
            self.token,
            window.value().to_int(),
            frame.data,
            frame.data.length(),
            frame.text,
            frame.text.length(),
          )
        } else {
          native_present_mixed(
            2,
            self.token,
            window.value().to_int(),
            frame.data,
            frame.data.length(),
            frame.text,
            frame.text.length(),
          )
        }
        outcome(status, "present")
      }
    }
  }
}

///|
/// Present a scene snapshot using ABI 6 and unconditionally return the
/// captured RGBA8 row-major top-to-bottom pixel buffer as `(width, height, rgba)`.
pub fn Host::present_and_capture(
  self : Host,
  window : @platform.WindowId,
  snapshot : @scene.SceneSnapshot,
) -> Result[(Int32, Int32, FixedArray[Byte]), @diagnostics.FrameworkError] {
  let (has_text, _, _, _, _) = match preflight_supported_scene(snapshot) {
    Ok(flags) => flags
    Err(error) => return Err(error)
  }
  if has_text {
    match @linux_text.require_grayscale_raster() {
      Ok(_) => ()
      Err(_) => return Err(backend_error(1, "present_and_capture"))
    }
  }
  let frame = match mixed_frame_data_with_stride(snapshot, true) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let status = native_present_capture_styled_text(
    6,
    self.token,
    window.value().to_int(),
    frame.data,
    frame.data.length(),
    frame.text,
    frame.text.length(),
  )
  match outcome(status, "present_and_capture") {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let metrics : FixedArray[Double] = FixedArray::make(3, 0.0)
  match
    outcome(
      native_capture_frame_metrics(self.token, window.value().to_int(), metrics),
      "present_and_capture",
    ) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let width = metrics[0].to_int()
  let height = metrics[1].to_int()
  if !exact_i32(metrics[0]) ||
    !exact_i32(metrics[1]) ||
    width <= 0 ||
    height <= 0 {
    return Err(backend_error(2, "present_and_capture"))
  }
  let bytes64 = width.to_int64() * height.to_int64() * 4L
  if bytes64 <= 0L || bytes64 > 67108864L {
    return Err(backend_error(8, "present_and_capture"))
  }
  let output : FixedArray[Byte] = FixedArray::make(
    bytes64.to_int(),
    (0).to_byte(),
  )
  match
    outcome(
      native_capture_frame_copy(
        self.token,
        window.value().to_int(),
        output,
        output.length(),
      ),
      "present_and_capture",
    ) {
    Ok(_) => Ok((width, height, output))
    Err(error) => Err(error)
  }
}

///|
pub fn Host::require_capability(
  self : Host,
  capability : @platform.Capability,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match capability {
    @platform.NativeWindow
    | @platform.QuadFrames
    | @platform.PointerKeyboard
    | @platform.RendererRecovery => Ok(())
    @platform.GrayscaleTextFrames =>
      match @linux_text.require_grayscale_raster() {
        Ok(_) => Ok(())
        Err(_) => Err(backend_error(1, "require_capability"))
      }
    @platform.Clipboard =>
      outcome(native_capability(self.token, 1), "require_capability")
    @platform.Cursor =>
      outcome(native_capability(self.token, 2), "require_capability")
    @platform.DirectKeyboardText =>
      direct_text_capability_outcome(native_capability(self.token, 3))
    _ => Err(backend_error(1, "require_capability"))
  }
}

///|
/// Read the active UTF-8 selection. The Wayland offer is consumed through a
/// bounded pipe transfer on the owner thread; no process-local cache is used.
pub fn Host::read_clipboard(
  self : Host,
) -> Result[String, @diagnostics.FrameworkError] {
  match outcome(native_read_clipboard(self.token), "read_clipboard") {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  let length = native_clipboard_length(self.token)
  if length < 0 {
    return Err(backend_error(-length, "read_clipboard"))
  }
  if length > 16 * 1024 * 1024 {
    return Err(backend_error(8, "read_clipboard"))
  }
  let bytes = Bytes::makei(length, _ => (0).to_byte())
  match
    outcome(native_clipboard_copy(self.token, bytes, length), "read_clipboard") {
    Err(error) => Err(error)
    Ok(_) =>
      try @utf8.decode(bytes) catch {
        _ => Err(backend_error(2, "read_clipboard"))
      } noraise {
        text => Ok(text)
      }
  }
}

///|
pub fn Host::write_clipboard(
  self : Host,
  text : String,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let bytes = @utf8.encode(text)
  outcome(
    native_write_clipboard(self.token, bytes, bytes.length()),
    "write_clipboard",
  )
}

///|
pub fn Host::set_cursor(
  self : Host,
  cursor : @platform.Cursor,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let tag = match cursor {
    @platform.Arrow => 0
    @platform.PointingHand => 1
    @platform.Text => 2
  }
  outcome(native_set_cursor(self.token, tag), "set_cursor")
}

///|
/// Reject portable identities that cannot be represented by the native ABI.
fn direct_window_token(
  window : @platform.WindowId,
  operation : String,
) -> Result[Int32, @diagnostics.FrameworkError] {
  let value = window.value()
  if value < 1L || value > 2147483647L {
    Err(backend_error(3, operation))
  } else {
    Ok(value.to_int())
  }
}

///|
/// Explicitly arm or disarm copied direct-keyboard text for this logical
/// window. Keyboard text remains unsupported until the native target admits it.
pub fn Host::set_direct_keyboard_text(
  self : Host,
  window : @platform.WindowId,
  enabled : Bool,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let native_window = match
    direct_window_token(window, "set_direct_keyboard_text") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  outcome(
    native_direct_keyboard_text_mode(
      self.token,
      native_window,
      if enabled {
        1
      } else {
        0
      },
    ),
    "set_direct_keyboard_text",
  )
}

///|
/// Current positive, nonwrapping epoch of an armed native direct-text target.
pub fn Host::direct_keyboard_text_epoch(
  self : Host,
  window : @platform.WindowId,
) -> Result[Int32, @diagnostics.FrameworkError] {
  let native_window = match
    direct_window_token(window, "direct_keyboard_text_epoch") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let epoch = native_direct_keyboard_text_epoch(self.token, native_window)
  if epoch > 0 {
    Ok(epoch)
  } else if epoch < 0 {
    Err(backend_error(-epoch, "direct_keyboard_text_epoch"))
  } else {
    Err(backend_error(3, "direct_keyboard_text_epoch"))
  }
}

///|
pub fn Host::set_candidate_rect(
  _self : Host,
  _window : @platform.WindowId,
  _rect : @primitives.Rect,
) -> Result[Unit, @diagnostics.FrameworkError] {
  Err(backend_error(1, "set_candidate_rect"))
}

///|
fn logical_dimension(
  value : Double,
  operation : String,
) -> Result[Int32, @diagnostics.FrameworkError] {
  if value != value || value < 1.0 || value > 16384.0 {
    return Err(backend_error(3, operation))
  }
  let integer = value.to_int()
  if integer.to_double() != value {
    Err(backend_error(3, operation))
  } else {
    Ok(integer)
  }
}

///|
pub impl @platform.Backend for Host with fn require_capability(
  self,
  capability : @platform.Capability,
) -> Result[Unit, @diagnostics.FrameworkError] {
  self.require_capability(capability)
}

///|
pub impl @platform.Backend for Host with fn stop(self) -> Result[
  Unit,
  @diagnostics.FrameworkError,
] {
  self.stop()
}

///|
pub impl @platform.Backend for Host with fn create_window(
  self,
  title : String,
  width : Double,
  height : Double,
) -> Result[@platform.WindowId, @diagnostics.FrameworkError] {
  let width = match logical_dimension(width, "create_window") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let height = match logical_dimension(height, "create_window") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  self.create_window(width, height, title)
}

///|
pub impl @platform.Backend for Host with fn set_title(
  self,
  window : @platform.WindowId,
  title : String,
) -> Result[Unit, @diagnostics.FrameworkError] {
  self.set_title(window, title)
}

///|
pub impl @platform.Backend for Host with fn set_size(
  self,
  window : @platform.WindowId,
  width : Double,
  height : Double,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let width = match logical_dimension(width, "set_size") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let height = match logical_dimension(height, "set_size") {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  self.set_size(window, width, height)
}

///|
pub impl @platform.Backend for Host with fn window_metrics(
  self,
  window : @platform.WindowId,
) -> Result[(Double, Double, Double), @diagnostics.FrameworkError] {
  self.window_metrics(window)
}

///|
pub impl @platform.Backend for Host with fn next_event(
  self,
  timeout_ms~ : Int32 = 16,
) -> Result[@platform.Event?, @diagnostics.FrameworkError] {
  self.next_event(timeout_ms~)
}

///|
pub impl @platform.Backend for Host with fn present(
  self,
  window : @platform.WindowId,
  snapshot : @scene.SceneSnapshot,
) -> Result[Unit, @diagnostics.FrameworkError] {
  self.present(window, snapshot)
}

///|
pub impl @platform.Backend for Host with fn request_close(
  self,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  self.request_close(window)
}

///|
pub impl @platform.Backend for Host with fn destroy_window(
  self,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  self.destroy_window(window)
}

///|
pub impl @platform.Backend for Host with fn wake(self) -> Result[
  Unit,
  @diagnostics.FrameworkError,
] {
  self.wake()
}

///|
pub impl @platform.Backend for Host with fn request_exit(self) -> Result[
  Unit,
  @diagnostics.FrameworkError,
] {
  self.request_exit()
}

///|
/// Request application close policy; this does not destroy the native window.
pub fn Host::request_close(
  self : Host,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  outcome(native_close(self.token, window.value().to_int()), "request_close")
}
