///|
struct Rgba {
  r : Int32
  g : Int32
  b : Int32
  a : Int32
}

///|
fn rgba(r : Int32, g : Int32, b : Int32, a : Int32) -> Rgba {
  { r, g, b, a, }
}

///|
fn w_bg() -> Rgba {
  rgba(16, 32, 48, 255)
}

///|
fn w_rect_initial() -> Rgba {
  rgba(230, 120, 40, 255)
}

///|
fn w_rect_updated() -> Rgba {
  rgba(80, 220, 240, 255)
}

///|
fn w_clip_color() -> Rgba {
  rgba(40, 200, 120, 255)
}

///|
fn w2_bg() -> Rgba {
  rgba(60, 20, 90, 255)
}

///|
fn w2_rect() -> Rgba {
  rgba(200, 200, 40, 255)
}

///|
fn color_of(value : Rgba) -> @primitives.Color {
  match @primitives.Color::rgba(value.r, value.g, value.b, value.a) {
    Ok(c) => c
    Err(_) => abort("invalid color")
  }
}

///|
fn rect_of(x : Double, y : Double, w : Double, h : Double) -> @primitives.Rect {
  match @primitives.Rect::new(x, y, w, h) {
    Ok(r) => r
    Err(_) => abort("invalid rect")
  }
}

///|
fn[T] required(result : Result[T, @diagnostics.FrameworkError]) -> T {
  match result {
    Ok(value) => value
    Err(error) => abort("\{error.operation()}: \{error.code().label()}")
  }
}

///|
fn rgba_text(p : Rgba) -> String {
  "\{p.r},\{p.g},\{p.b},\{p.a}"
}

///|
fn channel_close(a : Int32, b : Int32) -> Bool {
  let d = a - b
  (if d < 0 { -d } else { d }) <= 2
}

///|
/// Software Mesa rasterizes axis-aligned solid quads into exact RGBA8 bytes.
/// A tolerance of 2/255 absorbs only GL/EGL channel rounding; it is far below
/// the separated colors used by the fixtures (each differs by >= 24/255).
fn rgba_close(actual : Rgba, expected : Rgba) -> Bool {
  channel_close(actual.r, expected.r) &&
  channel_close(actual.g, expected.g) &&
  channel_close(actual.b, expected.b) &&
  channel_close(actual.a, expected.a)
}

///|
fn pixel_at(
  pixels : FixedArray[Byte],
  width : Int32,
  height : Int32,
  x : Int32,
  y : Int32,
) -> Rgba? {
  if x < 0 || y < 0 || x >= width || y >= height {
    return None
  }
  let idx = (y * width + x) * 4
  if idx + 3 >= pixels.length() {
    return None
  }
  Some({
    r: pixels[idx].to_int(),
    g: pixels[idx + 1].to_int(),
    b: pixels[idx + 2].to_int(),
    a: pixels[idx + 3].to_int(),
  })
}

///|
fn expect_pixel(
  errors : Array[String],
  pixels : FixedArray[Byte],
  width : Int32,
  height : Int32,
  x : Int32,
  y : Int32,
  expected : Rgba,
  label : String,
) -> Unit {
  match pixel_at(pixels, width, height, x, y) {
    None =>
      errors.push(
        label + ": no pixel at (" + x.to_string() + "," + y.to_string() + ")",
      )
    Some(actual) =>
      if !rgba_close(actual, expected) {
        errors.push(
          label +
          ": pixel (" +
          x.to_string() +
          "," +
          y.to_string() +
          ")=" +
          rgba_text(actual) +
          " expected=" +
          rgba_text(expected),
        )
      }
  }
}

///|
/// Window 1: opaque background, asymmetric solid rectangle, and an opaque
/// rectangle clipped by a smaller chain rectangle. Geometry is intentionally
/// not symmetric so a top/bottom or left/right swap changes the sampled pixels.
fn w1_scene(
  width : Int32,
  height : Int32,
  rect_color : Rgba,
) -> @scene.SceneSnapshot {
  let viewport = rect_of(0.0, 0.0, width.to_double(), height.to_double())
  let identity = @scene.AffineTransform::identity()
  let rect_bounds = rect_of(24.0, 16.0, 90.0, 44.0)
  let clip_bounds = rect_of(130.0, 70.0, 70.0, 50.0)
  let clip_rect = rect_of(145.0, 85.0, 35.0, 20.0)
  let chain = @scene.ClipChain::new(1, [clip_rect])
  let items : Array[@scene.SceneItem] = [
    @scene.SceneItem::quad(1UL, viewport, color_of(w_bg()), identity, 1.0, None).unwrap(),
    @scene.SceneItem::quad(
      2UL,
      rect_bounds,
      color_of(rect_color),
      identity,
      1.0,
      None,
    ).unwrap(),
    @scene.SceneItem::quad(
      3UL,
      clip_bounds,
      color_of(w_clip_color()),
      identity,
      1.0,
      Some(1),
    ).unwrap(),
  ]
  @scene.SceneSnapshot::new(viewport, 1.0, [], [chain], items).unwrap()
}

///|
fn w2_scene(width : Int32, height : Int32) -> @scene.SceneSnapshot {
  let viewport = rect_of(0.0, 0.0, width.to_double(), height.to_double())
  let identity = @scene.AffineTransform::identity()
  let rect_bounds = rect_of(30.0, 24.0, 60.0, 36.0)
  let items : Array[@scene.SceneItem] = [
    @scene.SceneItem::quad(
      1UL,
      viewport,
      color_of(w2_bg()),
      identity,
      1.0,
      None,
    ).unwrap(),
    @scene.SceneItem::quad(
      2UL,
      rect_bounds,
      color_of(w2_rect()),
      identity,
      1.0,
      None,
    ).unwrap(),
  ]
  @scene.SceneSnapshot::new(viewport, 1.0, [], [], items).unwrap()
}

///|
fn check_w1(
  pixels : FixedArray[Byte],
  width : Int32,
  height : Int32,
  rect_color : Rgba,
  label : String,
) -> Array[String] {
  let errors : Array[String] = []
  let w = width.to_int()
  let h = height.to_int()
  if pixels.length() != w * h * 4 {
    errors.push(
      label +
      ": byte length=" +
      pixels.length().to_string() +
      " expected=" +
      (w * h * 4).to_string(),
    )
  }
  expect_pixel(errors, pixels, w, h, 2, 2, w_bg(), label + ".bg_top_left")
  expect_pixel(errors, pixels, w, h, 30, 22, rect_color, label + ".rect_inside")
  // Vertical orientation: a row-flipped frame places the rect near the bottom.
  expect_pixel(
    errors,
    pixels,
    w,
    h,
    30,
    h - 20,
    w_bg(),
    label + ".vertical_orientation",
  )
  // Horizontal orientation: a column-flipped frame places the rect on the right.
  expect_pixel(
    errors,
    pixels,
    w,
    h,
    w - 60,
    22,
    w_bg(),
    label + ".horizontal_orientation",
  )
  expect_pixel(
    errors,
    pixels,
    w,
    h,
    160,
    95,
    w_clip_color(),
    label + ".clip_inside",
  )
  expect_pixel(
    errors,
    pixels,
    w,
    h,
    135,
    75,
    w_bg(),
    label + ".outside_clip_left",
  )
  expect_pixel(
    errors,
    pixels,
    w,
    h,
    190,
    115,
    w_bg(),
    label + ".outside_clip_right",
  )
  errors
}

///|
fn check_w2(
  pixels : FixedArray[Byte],
  width : Int32,
  height : Int32,
  label : String,
) -> Array[String] {
  let errors : Array[String] = []
  let w = width.to_int()
  let h = height.to_int()
  if pixels.length() != w * h * 4 {
    errors.push(
      label +
      ": byte length=" +
      pixels.length().to_string() +
      " expected=" +
      (w * h * 4).to_string(),
    )
  }
  expect_pixel(errors, pixels, w, h, 5, 5, w2_bg(), label + ".bg_top_left")
  expect_pixel(errors, pixels, w, h, 40, 30, w2_rect(), label + ".rect_inside")
  expect_pixel(
    errors,
    pixels,
    w,
    h,
    40,
    h - 40,
    w2_bg(),
    label + ".vertical_orientation",
  )
  expect_pixel(
    errors,
    pixels,
    w,
    h,
    w - 60,
    30,
    w2_bg(),
    label + ".horizontal_orientation",
  )
  errors
}

///|
fn flip_vertical(
  pixels : FixedArray[Byte],
  width : Int32,
  height : Int32,
) -> FixedArray[Byte] {
  let out : FixedArray[Byte] = FixedArray::make(pixels.length(), b'\x00')
  for y = 0; y < height; y = y + 1 {
    for x = 0; x < width; x = x + 1 {
      let src = ((height - 1 - y) * width + x) * 4
      let dst = (y * width + x) * 4
      for c = 0; c < 4; c = c + 1 {
        out[dst + c] = pixels[src + c]
      }
    }
  }
  out
}

///|
fn flip_horizontal(
  pixels : FixedArray[Byte],
  width : Int32,
  height : Int32,
) -> FixedArray[Byte] {
  let out : FixedArray[Byte] = FixedArray::make(pixels.length(), b'\x00')
  for y = 0; y < height; y = y + 1 {
    for x = 0; x < width; x = x + 1 {
      let src = (y * width + (width - 1 - x)) * 4
      let dst = (y * width + x) * 4
      for c = 0; c < 4; c = c + 1 {
        out[dst + c] = pixels[src + c]
      }
    }
  }
  out
}

///|
fn drain(host : @native.Host) -> Unit {
  for _i = 0; _i < 8; _i = _i + 1 {
    match host.dispatch(0) {
      Ok(events) => if events.length() == 0 { return }
      Err(_) => return
    }
  }
}

///|
fn present_capture(
  host : @native.Host,
  window : @platform.WindowId,
  snapshot : @scene.SceneSnapshot,
) -> (Int32, Int32, FixedArray[Byte]) {
  let mut tries = 0
  while tries < 400 {
    match host.present_and_capture(window, snapshot) {
      Ok(result) => return result
      Err(error) =>
        if error.code() is @diagnostics.Busy {
          // A previous frame completion is still queued; drain it so the next
          // present is not rejected as backpressure.
          ignore(host.dispatch(20))
          tries += 1
        } else {
          abort(
            "present_and_capture: \{error.operation()}: \{error.code().label()}",
          )
        }
    }
  }
  abort("present_and_capture timed out waiting for frame completion")
}

///|
fn sync_size(
  host : @native.Host,
  window : @platform.WindowId,
  target_w : Int32,
  target_h : Int32,
) -> Bool {
  for _i = 0; _i < 100; _i = _i + 1 {
    ignore(host.dispatch(20))
    match host.window_metrics(window) {
      Ok((w, h, _)) =>
        if w == target_w.to_double() && h == target_h.to_double() {
          return true
        }
      Err(_) => ()
    }
  }
  false
}

///|
fn main {
  let host = required(@native.Host::start())
  required(host.require_capability(@platform.NativeWindow))
  required(host.require_capability(@platform.QuadFrames))
  let w1 = required(host.create_window(220, 140, "gpui.mbt X11 readback main"))
  let w2 = required(
    host.create_window(180, 120, "gpui.mbt X11 readback second"),
  )
  drain(host)
  println(
    "GPUI_X11_READBACK started window=\{w1.value()} window2=\{w2.value()} width=220 height=140 window2_width=180 window2_height=120",
  )
  let failures : Array[String] = []

  // 1. Initial frame: dimensions, byte length, exact expected pixels, clip,
  //    and top-to-bottom orientation.
  let (iw, ih, initial_pixels) = present_capture(
    host,
    w1,
    w1_scene(220, 140, w_rect_initial()),
  )
  drain(host)
  let initial_errors = check_w1(
    initial_pixels,
    iw,
    ih,
    w_rect_initial(),
    "initial",
  )
  if iw != 220 || ih != 140 {
    initial_errors.push(
      "initial dimensions=" + iw.to_string() + "x" + ih.to_string(),
    )
  }
  for err in initial_errors {
    failures.push(err)
  }
  let bg_px = pixel_at(initial_pixels, iw.to_int(), ih.to_int(), 2, 2)
  let rect_px = pixel_at(initial_pixels, iw.to_int(), ih.to_int(), 30, 22)
  let clip_px = pixel_at(initial_pixels, iw.to_int(), ih.to_int(), 160, 95)
  let clip_out_px = pixel_at(initial_pixels, iw.to_int(), ih.to_int(), 135, 75)
  match (bg_px, rect_px, clip_px, clip_out_px) {
    (Some(bg), Some(rect), Some(clip), Some(clip_out)) =>
      println(
        "GPUI_X11_READBACK capture window=\{w1.value()} phase=initial width=\{iw} height=\{ih} bytes=\{initial_pixels.length()} px_bg=\{rgba_text(bg)} px_rect=\{rgba_text(rect)} px_clip=\{rgba_text(clip)} px_clip_out=\{rgba_text(clip_out)}",
      )
    _ => failures.push("initial sample pixels unavailable")
  }

  // 2. Updated frame: a distinct color must replace the old one (a stale
  //    frame still holding the previous color must fail).
  let (uw, uh, updated_pixels) = present_capture(
    host,
    w1,
    w1_scene(220, 140, w_rect_updated()),
  )
  drain(host)
  let updated_errors = check_w1(
    updated_pixels,
    uw,
    uh,
    w_rect_updated(),
    "updated",
  )
  for err in updated_errors {
    failures.push(err)
  }
  let stale_errors = check_w1(
    initial_pixels,
    220,
    140,
    w_rect_updated(),
    "neg_stale",
  )
  let stale_detected = stale_errors.length() > 0
  let updated_rect_px = pixel_at(
    updated_pixels,
    uw.to_int(),
    uh.to_int(),
    30,
    22,
  )
  let old_rect_visible = match
    pixel_at(updated_pixels, uw.to_int(), uh.to_int(), 30, 22) {
    Some(p) => rgba_close(p, w_rect_initial())
    None => true
  }
  match updated_rect_px {
    Some(p) =>
      println(
        "GPUI_X11_READBACK updated window=\{w1.value()} width=\{uw} height=\{uh} px_rect=\{rgba_text(p)} px_old_absent=\{(!old_rect_visible).to_string()}",
      )
    None => failures.push("updated rect pixel unavailable")
  }
  print_negative(failures, "stale_frame", stale_detected)

  // 3. Resize: dimensions and pixels must follow the new size.
  required(host.set_size(w1, 280, 180))
  if !sync_size(host, w1, 280, 180) {
    failures.push("resize to 280x180 did not commit")
  }
  let (rw, rh, resized_pixels) = present_capture(
    host,
    w1,
    w1_scene(280, 180, w_rect_updated()),
  )
  drain(host)
  let resized_errors = check_w1(
    resized_pixels,
    rw,
    rh,
    w_rect_updated(),
    "resized",
  )
  if rw != 280 || rh != 180 {
    resized_errors.push(
      "resized dimensions=" + rw.to_string() + "x" + rh.to_string(),
    )
  }
  for err in resized_errors {
    failures.push(err)
  }
  let resized_rect_px = pixel_at(
    resized_pixels,
    rw.to_int(),
    rh.to_int(),
    30,
    22,
  )
  match resized_rect_px {
    Some(p) =>
      println(
        "GPUI_X11_READBACK resized window=\{w1.value()} width=\{rw} height=\{rh} bytes=\{resized_pixels.length()} px_rect=\{rgba_text(p)}",
      )
    None => failures.push("resized rect pixel unavailable")
  }
  let wrong_dims_errors = check_w1(
    resized_pixels,
    279,
    180,
    w_rect_updated(),
    "neg_wrong_dims",
  )
  let wrong_dims_detected = wrong_dims_errors.length() > 0
  print_negative(failures, "wrong_dimensions", wrong_dims_detected)

  // 4. Second window: independent surface/content, and the first window's
  //    stored readback must remain its own after the second window presents.
  let (w2w, w2h, w2_pixels) = present_capture(host, w2, w2_scene(180, 120))
  drain(host)
  let w2_errors = check_w2(w2_pixels, w2w, w2h, "window2")
  if w2w != 180 || w2h != 120 {
    w2_errors.push(
      "window2 dimensions=" + w2w.to_string() + "x" + w2h.to_string(),
    )
  }
  for err in w2_errors {
    failures.push(err)
  }
  // A valid second-window frame checked as window 1 must be rejected.
  let wrong_window_errors = check_w1(
    w2_pixels,
    220,
    140,
    w_rect_initial(),
    "neg_wrong_window",
  )
  print_negative(failures, "wrong_window", wrong_window_errors.length() > 0)
  let w2_bg_px = pixel_at(w2_pixels, w2w.to_int(), w2h.to_int(), 5, 5)
  let w2_rect_px = pixel_at(w2_pixels, w2w.to_int(), w2h.to_int(), 40, 30)
  match (w2_bg_px, w2_rect_px) {
    (Some(bg), Some(rect)) =>
      println(
        "GPUI_X11_READBACK isolated window=\{w2.value()} width=\{w2w} height=\{w2h} bytes=\{w2_pixels.length()} px_bg=\{rgba_text(bg)} px_rect=\{rgba_text(rect)}",
      )
    _ => failures.push("window2 sample pixels unavailable")
  }
  // Read back window 1's stored frame after window 2 has presented. This uses
  // the unconditional frame readback (no new present), so window mixing or a
  // host-global frame buffer is detected.
  let mut stored_w1_ok = false
  match host.frame_metrics(w1) {
    Ok((mw, mh, _)) =>
      if mw != 280 || mh != 180 {
        failures.push(
          "window1 stored readback metrics=" +
          mw.to_string() +
          "x" +
          mh.to_string(),
        )
      } else {
        let out : FixedArray[Byte] = FixedArray::make(280 * 180 * 4, b'\x00')
        match host.copy_frame(w1, out) {
          Ok(_) => {
            let stored_errors = check_w1(
              out,
              280,
              180,
              w_rect_updated(),
              "w1_stored_after_w2",
            )
            for err in stored_errors {
              failures.push(err)
            }
            stored_w1_ok = stored_errors.length() == 0
          }
          Err(error) =>
            failures.push(
              "window1 stored copy_frame: " +
              error.operation() +
              ":" +
              error.code().label(),
            )
        }
      }
    Err(error) =>
      failures.push(
        "window1 stored metrics: " +
        error.operation() +
        ":" +
        error.code().label(),
      )
  }
  println(
    "GPUI_X11_READBACK cross_window window=\{w1.value()} window2=\{w2.value()} stored_w1_ok=\{stored_w1_ok}",
  )

  // 5. Negative buffer checks: the same checker used for real capture must
  //    reject an all-black frame and vertically/horizontally swapped frames.
  let black : FixedArray[Byte] = FixedArray::make(
    updated_pixels.length(),
    b'\x00',
  )
  let black_errors = check_w1(black, 220, 140, w_rect_updated(), "neg_black")
  print_negative(failures, "all_black", black_errors.length() > 0)
  let flipped_v = flip_vertical(updated_pixels, 220, 140)
  let flip_v_errors = check_w1(
    flipped_v,
    220,
    140,
    w_rect_updated(),
    "neg_flip_vertical",
  )
  print_negative(failures, "swapped_vertical", flip_v_errors.length() > 0)
  let flipped_h = flip_horizontal(updated_pixels, 220, 140)
  let flip_h_errors = check_w1(
    flipped_h,
    220,
    140,
    w_rect_updated(),
    "neg_flip_horizontal",
  )
  print_negative(failures, "swapped_horizontal", flip_h_errors.length() > 0)

  ignore(host.destroy_window(w2))
  ignore(host.destroy_window(w1))
  required(host.stop())
  if failures.length() > 0 {
    for err in failures {
      println("GPUI_X11_READBACK fail " + err)
    }
    abort("X11 readback verification failed")
  }
  println(
    "GPUI_X11_READBACK_PASS window=\{w1.value()} window2=\{w2.value()} initial=220x140 initial_bytes=\{initial_pixels.length()} updated=220x140 updated_bytes=\{updated_pixels.length()} resized=280x180 resized_bytes=\{resized_pixels.length()} second=180x120 second_bytes=\{w2_pixels.length()} negative=6",
  )
}

///|
fn print_negative(
  failures : Array[String],
  name : String,
  detected : Bool,
) -> Unit {
  if !detected {
    failures.push("negative case " + name + " was not detected")
  }
  println(
    "GPUI_X11_READBACK negative case=\{name} detected=\{detected.to_string()}",
  )
}
