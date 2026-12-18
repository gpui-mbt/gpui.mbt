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
test "headless_egl multi-window lifecycle and resize without display" {
  let host = match Host::start() {
    Ok(h) => h
    Err(error) => fail("Host::start failed: \{error.code()}")
  }
  let w1 = match host.create_window(160, 90, "Window 1") {
    Ok(id) => id
    Err(error) => fail("create_window 1 failed: \{error.code()}")
  }
  let w2 = match host.create_window(200, 120, "Window 2") {
    Ok(id) => id
    Err(error) => fail("create_window 2 failed: \{error.code()}")
  }
  assert_true(w1 != w2)
  assert_eq(host.window_metrics(w1), Ok((160.0, 90.0, 1.0)))
  assert_eq(host.window_metrics(w2), Ok((200.0, 120.0, 1.0)))
  assert_eq(host.set_size(w1, 120, 80), Ok(()))
  assert_eq(host.window_metrics(w1), Ok((120.0, 80.0, 1.0)))
  assert_eq(host.window_metrics(w2), Ok((200.0, 120.0, 1.0)))
  assert_eq(host.destroy_window(w1), Ok(()))
  assert_true(host.window_metrics(w1) is Err(_))
  assert_eq(host.window_metrics(w2), Ok((200.0, 120.0, 1.0)))
  assert_eq(host.stop(), Ok(()))
}

///|
test "headless_egl multi-window present_and_capture rounded quad image and styled text" {
  let host = match Host::start() {
    Ok(h) => h
    Err(error) => fail("Host::start failed: \{error.code()}")
  }
  let w1 = match host.create_window(160, 90, "Shapes & Image") {
    Ok(id) => id
    Err(error) => fail("create_window 1 failed: \{error.code()}")
  }
  let w2 = match host.create_window(200, 100, "Quad & Text") {
    Ok(id) => id
    Err(error) => fail("create_window 2 failed: \{error.code()}")
  }
  // Upload a 2x2 solid blue RGBA8 image shared across the host.
  let img_bytes = Bytes::makei(16, fn(i) {
    match i % 4 {
      2 => (255).to_byte()
      3 => (255).to_byte()
      _ => (0).to_byte()
    }
  })
  let img_id = 42UL
  assert_eq(host.upload_image(img_id, 0, 2, 2, img_bytes), Ok(()))
  // Window 1: red rounded quad (radius=12) + blue image quad.
  let b1 = @scene.SceneBuilder::new(
    @primitives.Rect::new(0.0, 0.0, 160.0, 90.0).unwrap(),
    1.0,
  ).unwrap()
  let img_data = @scene.ImageData::new(
    2,
    2,
    1,
    "0000000000000000000000000000000000000000000000000000000000000042",
  ).unwrap()
  assert_eq(b1.register_image(img_id, img_data), Ok(()))
  let red = @scene.FloatRgba::new(1.0, 0.0, 0.0, 1.0).unwrap()
  let rounded_bounds = @primitives.Rect::new(10.0, 10.0, 60.0, 60.0).unwrap()
  assert_eq(
    b1.push_paint(
      @scene.RoundedQuad(bounds=rounded_bounds, radius=12.0),
      @scene.FloatSolid(red),
    ),
    Ok(()),
  )
  let img_rect = @primitives.Rect::new(90.0, 20.0, 40.0, 40.0).unwrap()
  assert_eq(b1.push_image(img_id, 0, img_rect, img_rect), Ok(()))
  let snap1 = b1.finish()
  let (cw1, ch1, px1) = match host.present_and_capture(w1, snap1) {
    Ok(v) => v
    Err(error) => fail("present_and_capture w1 failed: \{error.code()}")
  }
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
  let b2 = @scene.SceneBuilder::new(
    @primitives.Rect::new(0.0, 0.0, 200.0, 100.0).unwrap(),
    1.0,
  ).unwrap()
  let green = @primitives.Color::new(0, 255, 0, 255).unwrap()
  assert_eq(
    b2.push_quad(@primitives.Rect::new(0.0, 0.0, 40.0, 40.0).unwrap(), green),
    Ok(()),
  )
  let white = @primitives.Color::new(255, 255, 255, 255).unwrap()
  assert_eq(
    b2.push_styled_text_run(
      @primitives.Rect::new(50.0, 20.0, 140.0, 50.0).unwrap(),
      @primitives.Point::new(54.0, 24.0).unwrap(),
      "Hello",
      "sans",
      20.0,
      700,
      white,
    ),
    Ok(()),
  )
  let snap2 = b2.finish()
  let (cw2, ch2, px2) = match host.present_and_capture(w2, snap2) {
    Ok(v) => v
    Err(error) => fail("present_and_capture w2 failed: \{error.code()}")
  }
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
  assert_eq(host.release_image(img_id), Ok(()))
  assert_eq(host.stop(), Ok(()))
}
