///|
fn enhanced_scene_smoke() -> Unit raise {
  let host = @macos.Host::start_background().unwrap()
  defer ignore(host.stop())
  let window = host
    .create_window("gpui.mbt Metal ABI v4–v6", 192.0, 144.0)
    .unwrap()
  host.show_window_unfocused(window).unwrap()
  let (width, height, scale) = host.window_metrics(window).unwrap()
  let rect = (x, y, w, h) => @primitives.Rect::new(x, y, w, h).unwrap()
  let viewport = rect(0.0, 0.0, width, height)
  let identity = @scene.AffineTransform::identity()
  let black = @primitives.Color::rgba(0, 0, 0, 255).unwrap()
  let white = @primitives.Color::rgba(255, 255, 255, 255).unwrap()
  let green = @primitives.FloatColor::rgba(0.0, 1.0, 0.0, 1.0).unwrap()
  let gold = @primitives.FloatColor::rgba(1.0, 0.5, 0.0, 1.0).unwrap()
  let background = @scene.SceneItem::quad(
    1,
    viewport,
    black,
    identity,
    1.0,
    None,
  ).unwrap()
  let rounded = @scene.SceneItem::paint(
    2,
    @scene.PaintShape::rounded_quad(rect(8.0, 8.0, 48.0, 48.0), 16.0).unwrap(),
    @scene.FloatSolid(green),
    identity,
    1.0,
    None,
  ).unwrap()
  let border = @scene.SceneItem::paint(
    3,
    @scene.PaintShape::rounded_border(rect(64.0, 8.0, 48.0, 48.0), 12.0, 5.0).unwrap(),
    @scene.FloatSolid(gold),
    identity,
    1.0,
    None,
  ).unwrap()
  let paint = [background, rounded, border]
  host
  .present(
    window,
    @scene.SceneSnapshot::new(viewport, scale, [], [], [background]).unwrap(),
  )
  .unwrap()
  host
  .present(
    window,
    @scene.SceneSnapshot::new(viewport, scale, [], [], paint).unwrap(),
  )
  .unwrap()
  // A full-width UInt64 resource ID checks that JSON never routes it through Double.
  let rid = 18364758544493064720UL
  let resource = @scene.SceneResource::image(
    rid,
    @scene.ImageData::new(
      "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef", 2, 2, 2,
    ).unwrap(),
  )
  host
  .upload_image(
    rid, 0, 2, 2, b"\x00\xff\x00\xff\x00\xff\x00\xff\x00\xff\x00\xff\x00\xff\x00\xff",
  )
  .unwrap()
  let pixels = b"\xff\x00\x00\xff\x00\xff\x00\x00\x00\x00\xff\xff\xff\xff\xff\xff"
  host.upload_image(rid, 1, 2, 2, pixels).unwrap()
  let image = @scene.SceneItem::image(
    4,
    rid,
    1,
    rect(120.0, 8.0, 56.0, 48.0),
    rect(120.0, 8.0, 50.0, 48.0),
    identity,
    1.0,
    Some(2),
  ).unwrap()
  let clips = [@scene.ClipChain::new(2, [rect(120.0, 8.0, 56.0, 37.0)])]
  let image_items = [background, rounded, border, image]
  host
  .present(
    window,
    @scene.SceneSnapshot::new(viewport, scale, [resource], clips, image_items).unwrap(),
  )
  .unwrap()
  let normal = @scene.SceneItem::styled_text_run(
    5,
    rect(8.0, 62.0, 176.0, 38.0),
    @primitives.Point::new(12.0, 65.0).unwrap(),
    "日本語 Hh",
    "Helvetica",
    25.0,
    400,
    white,
    identity,
    1.0,
    None,
  ).unwrap()
  let bold = @scene.SceneItem::styled_text_run(
    6,
    rect(8.0, 102.0, 176.0, 38.0),
    @primitives.Point::new(12.0, 105.0).unwrap(),
    "日本語 Hh",
    "Helvetica",
    25.0,
    700,
    white,
    identity,
    1.0,
    None,
  ).unwrap()
  let scene = @scene.SceneSnapshot::new(viewport, scale, [resource], clips, [
    background, rounded, border, image, normal, bold,
  ]).unwrap()
  host.present(window, scene).unwrap()
  let (pw, ph, frame) = host.present_and_capture(window, scene).unwrap()
  assert_eq(pw, (width * scale).to_int())
  assert_eq(ph, (height * scale).to_int())
  assert_eq(frame.length(), pw * ph * 4)
  let get = (x : Int32, y : Int32, channel : Int32) => {
    let index = (
        (y.to_double() * scale).to_int() * pw + (x.to_double() * scale).to_int()
      ) *
      4
    frame[index + channel].to_int()
  }
  assert_true(get(10, 10, 1) < 12)
  assert_true(get(30, 25, 1) > 240)
  assert_true(get(88, 10, 0) > 220)
  assert_true(get(88, 32, 0) < 12)
  assert_true(get(128, 16, 0) > 220)
  assert_true(get(164, 16, 1) < 20) // transparent image quadrant
  assert_true(get(128, 43, 2) > 220)
  assert_true(get(171, 40, 0) < 12) // image_bounds crop
  assert_true(get(128, 48, 2) < 12) // scissor clip
  let mut regular_ink = 0
  let mut bold_ink = 0
  for y = 65; y < 100; y = y + 1 {
    for x = 12; x < 160; x = x + 1 {
      if get(x, y, 0) > 180 {
        regular_ink += 1
      }
      if get(x, y + 40, 0) > 180 {
        bold_ink += 1
      }
    }
  }
  assert_true(regular_ink > 200)
  assert_true(bold_ink > regular_ink)
  host.recover_renderer(window).unwrap()
  let (_, _, recovered) = host.present_and_capture(window, scene).unwrap()
  assert_true(recovered == frame)
  host.release_image(rid).unwrap()
  assert_eq(
    host.present_and_capture(window, scene).unwrap_err().operation(),
    "present_and_capture",
  )
  host.upload_image(rid, 1, 2, 2, pixels).unwrap()
  let (_, _, uploaded_again) = host.present_and_capture(window, scene).unwrap()
  assert_true(uploaded_again == frame)
  println(
    "macOS Metal scene ABI v1/v4/v5/v6: \{pw}x\{ph}, SDF fill/border, clipped straight-alpha image, styled Japanese glyphs, native capture and recovery passed",
  )
}
