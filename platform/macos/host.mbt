///|
/// Single UI owner. All methods must execute on the macOS main thread.
pub struct Host {
  priv marker : Int64
  priv text : Ref[TextInputOwner]
}

///|
pub fn Host::start() -> Result[Host, @diagnostics.FrameworkError] {
  match status(call(1, 0, 0.0, 0.0, b"", 0), "start") {
    Ok(_) => Ok({ marker: integer(9), text: Ref(text_input_owner()), })
    Err(error) => Err(error)
  }
}

///|
/// Start an accessory host whose windows remain hidden until explicitly ordered
/// behind other windows. This path never activates the app or makes a key window.
/// An older native library rejects the distinct operation rather than falling
/// back to foreground startup.
pub fn Host::start_background() -> Result[Host, @diagnostics.FrameworkError] {
  match status(call(17, 0, 0.0, 0.0, b"", 0), "start_background") {
    Ok(_) => Ok({ marker: integer(9), text: Ref(text_input_owner()), })
    Err(error) => Err(error)
  }
}

///|
/// Order one background-host window behind other windows without activation.
/// Unsupported for a host started with the regular foreground constructor.
pub fn Host::show_window_unfocused(
  self : Host,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  status(call(18, window.value(), 0.0, 0.0, b"", 0), "show_window_unfocused")
}

///|
pub fn Host::stop(self : Host) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  match status(call(2, 0, 0.0, 0.0, b"", 0), "stop") {
    Ok(_) => {
      self.text.val = text_input_owner()
      Ok(())
    }
    Err(error) => Err(error)
  }
}

///|
pub fn Host::create_window(
  self : Host,
  title : String,
  width : Double,
  height : Double,
) -> Result[@platform.WindowId, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  let bytes = @utf8.encode(title)
  match
    status(call(3, 0, width, height, bytes, bytes.length()), "create_window") {
    Ok(_) => Ok(@platform.WindowId::new(integer(0)))
    Err(error) => Err(error)
  }
}

///|
pub fn Host::set_title(
  self : Host,
  window : @platform.WindowId,
  title : String,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  let bytes = @utf8.encode(title)
  status(call(4, window.value(), 0.0, 0.0, bytes, bytes.length()), "set_title")
}

///|
pub fn Host::set_size(
  self : Host,
  window : @platform.WindowId,
  width : Double,
  height : Double,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  status(call(5, window.value(), width, height, b"", 0), "set_size")
}

///|
pub fn Host::request_close(
  self : Host,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  status(call(7, window.value(), 0.0, 0.0, b"", 0), "request_close")
}

///|
pub fn Host::destroy_window(
  self : Host,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  match status(call(8, window.value(), 0.0, 0.0, b"", 0), "destroy_window") {
    Ok(_) => {
      if self.text.val.armed && self.text.val.window == window.value() {
        self.text.val = text_input_owner()
      }
      Ok(())
    }
    Err(error) => Err(error)
  }
}

///|
pub fn Host::present(
  self : Host,
  window : @platform.WindowId,
  snapshot : @scene.SceneSnapshot,
) -> Result[Unit, @diagnostics.FrameworkError] {
  self.present_scene(window, snapshot, false, "present")
}

///|
fn scene_render_abi(
  snapshot : @scene.SceneSnapshot,
  operation : String,
) -> Result[Int32, @diagnostics.FrameworkError] {
  if snapshot.schema_version() != 1 {
    return Err(error(@diagnostics.UnsupportedCapability, operation))
  }
  let mut abi = if snapshot.resources().is_empty() { 1 } else { 5 }
  for item in snapshot.items() {
    match item {
      @scene.PaintItem(shape~, fill~, ..) => {
        match (shape, fill) {
          (
            @scene.RoundedQuad(..)
            | @scene.RoundedBorder(..),
            @scene.FloatSolid(_),
          ) => ()
          _ => return Err(error(@diagnostics.UnsupportedCapability, operation))
        }
        if shape.validate() is Err(_) || fill.validate() is Err(_) {
          return Err(error(@diagnostics.InvalidInput, operation))
        }
        abi = abi.max(4)
      }
      @scene.ImageItem(..) => abi = abi.max(5)
      @scene.StyledTextRunItem(font_family~, font_weight~, ..) => {
        if font_family.is_empty() || font_weight < 1 || font_weight > 1000 {
          return Err(error(@diagnostics.InvalidInput, operation))
        }
        abi = 6
      }
      _ => ()
    }
  }
  Ok(abi)
}

///|
fn Host::present_scene(
  self : Host,
  window : @platform.WindowId,
  scene : @scene.SceneSnapshot,
  capture : Bool,
  operation : String,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let abi = match scene_render_abi(scene, operation) {
    Ok(abi) => if capture { 6 } else { abi }
    Err(error) => return Err(error)
  }
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  let bytes = @utf8.encode(scene.canonical_json())
  if bytes.length() > 16777216 {
    return Err(error(@diagnostics.ResourceExhausted, operation))
  }
  if abi == 1 {
    status(call(9, window.value(), 0.0, 0.0, bytes, bytes.length()), operation)
  } else {
    status(
      native_present_scene(
        self.marker,
        window.value(),
        abi,
        if capture {
          1
        } else {
          0
        },
        bytes,
        bytes.length(),
      ),
      operation,
    )
  }
}

///|
/// Upload or replace a straight-alpha RGBA8 image frame. The host owns a copy
/// until it is released, including across explicit renderer recreation.
pub fn Host::upload_image(
  self : Host,
  resource_id : UInt64,
  frame_index : Int32,
  width : Int32,
  height : Int32,
  rgba : Bytes,
) -> Result[Unit, @diagnostics.FrameworkError] {
  let op = "upload_image"
  if frame_index < 0 ||
    frame_index >= 256 ||
    width < 1 ||
    width > 16384 ||
    height < 1 ||
    height > 16384 {
    return Err(error(@diagnostics.InvalidInput, op))
  }
  let size = width.to_int64() * height.to_int64() * 4L
  if size > 67108864L {
    return Err(error(@diagnostics.ResourceExhausted, op))
  }
  if rgba.length().to_int64() != size {
    return Err(error(@diagnostics.InvalidInput, op))
  }
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  status(
    native_upload_image(
      self.marker,
      resource_id.reinterpret_as_int64(),
      frame_index,
      width,
      height,
      rgba,
      rgba.length(),
    ),
    op,
  )
}

///|
/// Release every uploaded frame for this resource ID. Missing IDs are a no-op.
pub fn Host::release_image(
  self : Host,
  resource_id : UInt64,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  status(
    native_release_image(self.marker, resource_id.reinterpret_as_int64()),
    "release_image",
  )
}

///|
/// Present on the AppKit window and copy that completed Metal drawable into a
/// top-left RGBA8 array. Does not require test hooks or screen permissions.
pub fn Host::present_and_capture(
  self : Host,
  window : @platform.WindowId,
  snapshot : @scene.SceneSnapshot,
) -> Result[(Int32, Int32, FixedArray[Byte]), @diagnostics.FrameworkError] {
  let op = "present_and_capture"
  match self.present_scene(window, snapshot, true, op) {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  let dimensions : FixedArray[Int32] = FixedArray::make(2, 0)
  match
    status(native_capture_metrics(self.marker, window.value(), dimensions), op) {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  let width = dimensions[0]
  let height = dimensions[1]
  let size = width.to_int64() * height.to_int64() * 4L
  if width <= 0 || height <= 0 || size > 67108864L {
    return Err(error(@diagnostics.ConversionFailed, op))
  }
  let pixels : FixedArray[Byte] = FixedArray::make(size.to_int(), b'\x00')
  match
    status(
      native_capture_copy(self.marker, window.value(), pixels, pixels.length()),
      op,
    ) {
    Err(error) => Err(error)
    Ok(_) => Ok((width, height, pixels))
  }
}

///|
pub fn Host::wake(self : Host) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  status(call(10, 0, 0.0, 0.0, b"", 0), "wake")
}

///|
pub fn Host::request_exit(
  self : Host,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  status(call(11, 0, 0.0, 0.0, b"", 0), "request_exit")
}

///|
/// Rebuild Metal device, queue and pipeline state, then rebind all live window
/// layers while preserving their logical identities.
pub fn Host::recover_renderer(
  self : Host,
  window : @platform.WindowId,
) -> Result[Unit, @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  status(call(16, window.value(), 0.0, 0.0, b"", 0), "recover_renderer")
}

///|
fn error(
  code : @diagnostics.ErrorCode,
  operation : String,
) -> @diagnostics.FrameworkError {
  @diagnostics.FrameworkError::new(
    code,
    operation,
    subsystem="platform",
    backend="macos-metal",
  )
}

///|
fn status(
  value : Int32,
  operation : String,
) -> Result[Unit, @diagnostics.FrameworkError] {
  if value == 0 {
    return Ok(())
  }
  let code = match value {
    1 => @diagnostics.AppNotRunning
    5 => @diagnostics.InvalidInput
    9 => @diagnostics.UnsupportedCapability
    10 => @diagnostics.StaleHandle
    12 => @diagnostics.Busy
    13 => @diagnostics.ResourceExhausted
    14 => @diagnostics.WindowUnavailable
    15 => @diagnostics.SurfaceLost
    16 => @diagnostics.DeviceLost
    17 => @diagnostics.ConversionFailed
    18 => @diagnostics.WrongThread
    19 => @diagnostics.HostStopping
    _ => @diagnostics.NativeFailure
  }
  Err(error(code, operation))
}

///|
fn Host::check(self : Host) -> Result[Unit, @diagnostics.FrameworkError] {
  status(call(0, self.marker, 0.0, 0.0, b"", 0), "host_generation")
}

///|
/// Current logical content size and backing scale, sampled on the UI owner.
pub fn Host::window_metrics(
  self : Host,
  window : @platform.WindowId,
) -> Result[(Double, Double, Double), @diagnostics.FrameworkError] {
  match self.check() {
    Err(error) => return Err(error)
    Ok(_) => ()
  }
  match status(call(15, window.value(), 0.0, 0.0, b"", 0), "window_metrics") {
    Err(error) => Err(error)
    Ok(_) => Ok((number(3), number(4), number(0)))
  }
}
