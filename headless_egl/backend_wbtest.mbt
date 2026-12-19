///|
fn rgba_at(
  pixels : FixedArray[Byte],
  width : Int32,
  x : Int32,
  y : Int32,
) -> (Int32, Int32, Int32, Int32) {
  let idx = (y * width + x) * 4
  (
    pixels[idx].to_int(),
    pixels[idx + 1].to_int(),
    pixels[idx + 2].to_int(),
    pixels[idx + 3].to_int(),
  )
}

///|
fn[T] expect_ok(
  result : Result[T, @diagnostics.FrameworkError],
  context : String,
) -> T raise {
  match result {
    Ok(value) => value
    Err(_) => fail(context)
  }
}

///|
test "headless_egl multi-window lifecycle and resize without display" {
  let host = expect_ok(Host::start(), "Host::start failed")
  let w1 = expect_ok(
    host.create_window(160, 90, "Window 1"),
    "create_window 1 failed",
  )
  let w2 = expect_ok(
    host.create_window(200, 120, "Window 2"),
    "create_window 2 failed",
  )
  assert_true(w1 != w2)
  assert_eq(
    expect_ok(host.window_metrics(w1), "window_metrics w1"),
    (160.0, 90.0, 1.0),
  )
  assert_eq(
    expect_ok(host.window_metrics(w2), "window_metrics w2"),
    (200.0, 120.0, 1.0),
  )
  expect_ok(host.set_size(w1, 120, 80), "set_size w1")
  assert_eq(
    expect_ok(host.window_metrics(w1), "window_metrics w1 after resize"),
    (120.0, 80.0, 1.0),
  )
  assert_eq(
    expect_ok(host.window_metrics(w2), "window_metrics w2 unaffected"),
    (200.0, 120.0, 1.0),
  )
  expect_ok(host.destroy_window(w1), "destroy_window w1")
  assert_true(host.window_metrics(w1) is Err(_))
  assert_eq(
    expect_ok(host.window_metrics(w2), "window_metrics w2 after w1 destroy"),
    (200.0, 120.0, 1.0),
  )
  expect_ok(host.stop(), "stop")
}

///|
test "headless_egl hidden window creation and visibility transitions" {
  let host = expect_ok(Host::start(), "Host::start failed")
  let w1 = expect_ok(
    host.create_window(320, 200, "Hidden Main", visible=false),
    "create_window hidden failed",
  )
  let w2 = expect_ok(
    host.create_window(200, 150, "Visible Welcome", visible=true),
    "create_window visible failed",
  )
  // Drain initial Resized events.
  ignore(expect_ok(host.dispatch(0), "drain initial events"))
  // Setting visibility to current state is a no-op; flipping emits VisibilityChanged.
  expect_ok(host.set_visible(w1, false), "set_visible false noop")
  assert_eq(expect_ok(host.dispatch(0), "dispatch noop").length(), 0)
  expect_ok(host.set_visible(w1, true), "set_visible true")
  let events = expect_ok(host.dispatch(0), "dispatch visibility")
  assert_eq(events.length(), 1)
  assert_eq(events[0].window().value(), w1.value())
  assert_true(events[0].kind() is @platform.VisibilityChanged(true))
  // Destroying w2 leaves w1 alive.
  expect_ok(host.destroy_window(w2), "destroy w2")
  assert_eq(
    expect_ok(host.window_metrics(w1), "w1 alive after w2 destroy"),
    (320.0, 200.0, 1.0),
  )
  expect_ok(host.stop(), "stop")
}

///|
test "headless_egl multi-window present_and_capture rounded quad image and styled text" {
  let host = expect_ok(Host::start(), "Host::start failed")
  let w1 = expect_ok(
    host.create_window(160, 90, "Shapes & Image"),
    "create_window 1 failed",
  )
  let w2 = expect_ok(
    host.create_window(200, 100, "Quad & Text"),
    "create_window 2 failed",
  )
  // Upload a 2x2 solid blue RGBA8 image shared across the host.
  let img_bytes = Bytes::makei(16, fn(i) {
    match i % 4 {
      2 => (255).to_byte()
      3 => (255).to_byte()
      _ => (0).to_byte()
    }
  })
  let img_id = 42UL
  expect_ok(host.upload_image(img_id, 0, 2, 2, img_bytes), "upload_image")
  // Window 1: red rounded quad (radius=12) + blue image quad.
  let identity = @scene.AffineTransform::identity()
  let img_data = @scene.ImageData::new(
    "0000000000000000000000000000000000000000000000000000000000000042", 2, 2, 1,
  ).unwrap()
  let red = @primitives.FloatColor::rgba(1.0, 0.0, 0.0, 1.0).unwrap()
  let rounded_bounds = @primitives.Rect::new(10.0, 10.0, 60.0, 60.0).unwrap()
  let rounded_item = @scene.SceneItem::paint(
    1UL,
    @scene.RoundedQuad(bounds=rounded_bounds, radius=12.0),
    @scene.FloatSolid(red),
    identity,
    1.0,
    None,
  ).unwrap()
  let img_rect = @primitives.Rect::new(90.0, 20.0, 40.0, 40.0).unwrap()
  let img_item = @scene.SceneItem::image(
    2UL,
    img_id,
    0,
    img_rect,
    img_rect,
    identity,
    1.0,
    None,
  ).unwrap()
  let snap1 = @scene.SceneSnapshot::new(
    @primitives.Rect::new(0.0, 0.0, 160.0, 90.0).unwrap(),
    1.0,
    [@scene.SceneResource::image(img_id, img_data)],
    [],
    [rounded_item, img_item],
  ).unwrap()
  let (cw1, ch1, px1) = expect_ok(
    host.present_and_capture(w1, snap1),
    "present_and_capture w1 failed",
  )
  assert_eq(cw1, 160)
  assert_eq(ch1, 90)
  // Center of rounded quad should be red.
  let (r1, g1, bl1, a1) = rgba_at(px1, cw1, 40, 40)
  assert_true(r1 > 240 && g1 < 15 && bl1 < 15 && a1 > 240)
  // Top-left corner of rounded quad (10,10) should be clipped transparent by radius=12.
  let (_, _, _, corner_a) = rgba_at(px1, cw1, 10, 10)
  assert_true(corner_a < 20)
  // Center of image rect (110,40) should be blue.
  let (ir, ig, ib, ia) = rgba_at(px1, cw1, 110, 40)
  assert_true(ir < 15 && ig < 15 && ib > 240 && ia > 240)
  // Window 2: green quad + white bold styled text run.
  let green = @primitives.Color::rgba(0, 255, 0, 255).unwrap()
  let quad_item = @scene.SceneItem::quad(
    1UL,
    @primitives.Rect::new(0.0, 0.0, 40.0, 40.0).unwrap(),
    green,
    identity,
    1.0,
    None,
  ).unwrap()
  let white = @primitives.Color::rgba(255, 255, 255, 255).unwrap()
  let text_item = @scene.SceneItem::styled_text_run(
    2UL,
    @primitives.Rect::new(50.0, 20.0, 140.0, 50.0).unwrap(),
    @primitives.Point::new(54.0, 24.0).unwrap(),
    "Hello",
    "sans",
    20.0,
    700,
    white,
    identity,
    1.0,
    None,
  ).unwrap()
  let snap2 = @scene.SceneSnapshot::new(
    @primitives.Rect::new(0.0, 0.0, 200.0, 100.0).unwrap(),
    1.0,
    [],
    [],
    [quad_item, text_item],
  ).unwrap()
  let (cw2, ch2, px2) = expect_ok(
    host.present_and_capture(w2, snap2),
    "present_and_capture w2 failed",
  )
  assert_eq(cw2, 200)
  assert_eq(ch2, 100)
  // Green quad pixel at (20,20).
  let (r2, g2, bl2, a2) = rgba_at(px2, cw2, 20, 20)
  assert_true(r2 < 15 && g2 > 240 && bl2 < 15 && a2 > 240)
  // Verify at least some bright text pixels were rasterized inside (50..190, 20..70).
  let mut lit_text_pixels = 0
  for y = 20; y < 70; y = y + 1 {
    for x = 50; x < 190; x = x + 1 {
      let (tr, tg, tb, ta) = rgba_at(px2, cw2, x, y)
      if tr > 120 && tg > 120 && tb > 120 && ta > 120 {
        lit_text_pixels += 1
      }
    }
  }
  assert_true(lit_text_pixels > 20)
  expect_ok(host.release_image(img_id), "release_image")
  expect_ok(host.stop(), "stop")
}
