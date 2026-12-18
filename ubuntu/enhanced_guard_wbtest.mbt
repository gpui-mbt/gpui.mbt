///|
test "enhanced guard preserves full legacy quad and mixed ABI golden records" {
  let viewport = @primitives.Rect::new(0.0, 0.0, 100.0, 80.0).unwrap()
  let bounds = @primitives.Rect::new(5.0, 10.0, 40.0, 30.0).unwrap()
  let color = @primitives.Color::rgba(12, 34, 56, 128).unwrap()
  let transform = @scene.AffineTransform::identity()
  let quad = @scene.SceneItem::quad(1, bounds, color, transform, 0.5, None).unwrap()
  let legacy = @scene.SceneSnapshot::new(viewport, 1.5, [], [], [quad]).unwrap()
  let actual = frame_data(legacy).unwrap()
  let golden : Array[Double] = [
    0, 0, 100, 80, 1.5, 5, 10, 40, 30, 12, 34, 56, 128, 1, 0, 0, 1, 0, 0, 0.5, 0,
    0, 100, 80,
  ]
  assert_eq(actual.length(), golden.length())
  for i = 0; i < golden.length(); i = i + 1 {
    assert_eq(actual[i], golden[i])
  }
  let text = @scene.SceneItem::text(
    2,
    bounds,
    "Hi",
    12.0,
    color,
    transform,
    0.5,
    None,
  ).unwrap()
  let origin = @primitives.Point::new(2.0, 3.0).unwrap()
  let run = @scene.SceneItem::text_run(
    3,
    bounds,
    origin,
    "Hi",
    12.0,
    color,
    transform,
    0.5,
    None,
  ).unwrap()
  for item in [text, run] {
    let snapshot = @scene.SceneSnapshot::new(viewport, 1.5, [], [], [item]).unwrap()
    let frame = mixed_frame_data(snapshot).unwrap()
    let is_origin = item is @scene.TextRunItem(..)
    let expected : Array[Double] = [
      0,
      0,
      100,
      80,
      1.5,
      if is_origin {
        2
      } else {
        1
      },
      5,
      10,
      40,
      30,
      12,
      34,
      56,
      128,
      1,
      0,
      0,
      1,
      0,
      0,
      0.5,
      0,
      0,
      100,
      80,
      0,
      2,
      12,
    ]
    if is_origin {
      expected.push(2.0)
      expected.push(3.0)
    }
    assert_eq(frame.abi, if is_origin { 3 } else { 2 })
    assert_eq(frame.data.length(), expected.length())
    for i = 0; i < expected.length(); i = i + 1 {
      assert_eq(frame.data[i], expected[i])
    }
    assert_true(frame.text == b"Hi")
  }
}

///|
test "rounded quad and rounded border serialize to shape ABI v4" {
  let viewport = @primitives.Rect::new(0.0, 0.0, 100.0, 80.0).unwrap()
  let bounds = @primitives.Rect::new(5.0, 10.0, 40.0, 30.0).unwrap()
  let fill = @scene.FloatSolid(
    @primitives.FloatColor::rgba(0.2, 0.4, 0.6, 0.8).unwrap(),
  )
  let transform = @scene.AffineTransform::identity()
  let rquad = @scene.SceneItem::paint(
    1,
    @scene.PaintShape::rounded_quad(bounds, 6.0).unwrap(),
    fill,
    transform,
    0.5,
    None,
  ).unwrap()
  let rborder = @scene.SceneItem::paint(
    2,
    @scene.PaintShape::rounded_border(bounds, 6.0, 2.0).unwrap(),
    fill,
    transform,
    0.5,
    None,
  ).unwrap()
  for item in [rquad, rborder] {
    let snapshot = @scene.SceneSnapshot::new(viewport, 1.5, [], [], [item]).unwrap()
    assert_true(frame_data(snapshot) is Err(_))
    let frame = mixed_frame_data(snapshot).unwrap()
    let is_border = match item {
      @scene.PaintItem(shape=@scene.RoundedBorder(..), ..) => true
      _ => false
    }
    let expected : Array[Double] = [
      0,
      0,
      100,
      80,
      1.5,
      if is_border {
        4
      } else {
        3
      },
      5,
      10,
      40,
      30,
      51.0,
      102.0,
      153.0,
      204.0,
      1,
      0,
      0,
      1,
      0,
      0,
      0.5,
      0,
      0,
      100,
      80,
      0,
      0,
      0,
      0,
      0,
      6.0,
      if is_border {
        2.0
      } else {
        0.0
      },
    ]
    assert_eq(frame.abi, 4)
    assert_eq(frame.data.length(), expected.length())
    for i = 0; i < expected.length(); i = i + 1 {
      assert_eq(frame.data[i], expected[i])
    }
    assert_true(frame.text == b"")
  }
}

///|
test "enhanced paint fails before native staging including mixed and oversized text" {
  let viewport = @primitives.Rect::new(0.0, 0.0, 100.0, 80.0).unwrap()
  let color = @primitives.Color::rgba(12, 34, 56, 255).unwrap()
  let start = @primitives.FloatColor::rgba(1.0, 0.0, 0.0, 1.0).unwrap()
  let end = @primitives.FloatColor::rgba(0.0, 0.0, 1.0, 1.0).unwrap()
  let gradient = @scene.LinearGradient::new(
    90.0,
    start,
    0.0,
    end,
    1.0,
    @scene.Srgb,
  ).unwrap()
  let quad = @scene.PaintShape::rounded_quad(viewport, 0.0).unwrap()
  let rounded = @scene.PaintShape::rounded_quad(viewport, 8.0).unwrap()
  let border = @scene.PaintShape::rounded_border(viewport, 8.0, 2.0).unwrap()
  let polygon = @scene.PaintShape::convex_polygon([
    @primitives.Point::new(0.0, 0.0).unwrap(),
    @primitives.Point::new(30.0, 0.0).unwrap(),
    @primitives.Point::new(15.0, 20.0).unwrap(),
  ]).unwrap()
  let identity = @scene.AffineTransform::identity()
  let text = @scene.SceneItem::text(
    2,
    viewport,
    "Hi",
    12.0,
    color,
    identity,
    1.0,
    None,
  ).unwrap()
  let enhanced = [
    @scene.SceneItem::paint(
      1,
      quad,
      @scene.Gradient(gradient),
      identity,
      1.0,
      None,
    ).unwrap(),
    @scene.SceneItem::paint(
      1,
      border,
      @scene.Gradient(gradient),
      identity,
      1.0,
      None,
    ).unwrap(),
    @scene.SceneItem::paint(
      1,
      polygon,
      @scene.FloatSolid(start),
      identity,
      1.0,
      None,
    ).unwrap(),
    @scene.SceneItem::paint(
      1,
      polygon,
      @scene.Gradient(gradient),
      identity,
      1.0,
      None,
    ).unwrap(),
    // The public variant must get the same guard as validated constructors.
    @scene.PaintItem(
      id=1,
      shape=rounded,
      fill=@scene.Gradient(gradient),
      transform=identity,
      opacity=1.0,
      clip_chain_id=None,
    ),
  ]
  let host : Host = { token: -1, stopped: true, }
  for paint in enhanced {
    let overloaded : Array[@scene.SceneItem] = []
    for i = 0; i < 1025; i = i + 1 {
      overloaded.push(text)
    }
    overloaded.push(paint)
    for items in [[paint], [text, paint], [paint, text], overloaded] {
      let snapshot = @scene.SceneSnapshot::new(viewport, 1.0, [], [], items).unwrap()
      match frame_data(snapshot) {
        Ok(_) => fail("enhanced paint reached legacy native presentation")
        Err(error) => {
          assert_eq(
            error.code().label(),
            @diagnostics.UnsupportedCapability.label(),
          )
          assert_eq(error.operation(), "present")
        }
      }
      match mixed_frame_data(snapshot) {
        Ok(_) => fail("enhanced paint reached legacy native presentation")
        Err(error) => {
          assert_eq(
            error.code().label(),
            @diagnostics.UnsupportedCapability.label(),
          )
          assert_eq(error.operation(), "present")
        }
      }
      match host.present(@platform.WindowId::new(-1), snapshot) {
        Ok(_) => fail("enhanced paint reached legacy native presentation")
        Err(error) => {
          assert_eq(
            error.code().label(),
            @diagnostics.UnsupportedCapability.label(),
          )
          assert_eq(error.operation(), "present")
        }
      }
    }
  }
}

///|
test "image items serialize to ABI v5 with cropped UVs while legacy ABI rejects" {
  let viewport = @primitives.Rect::new(0.0, 0.0, 100.0, 100.0).unwrap()
  let identity = @scene.AffineTransform::identity()
  let metadata = @scene.ImageData::new(
    "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef", 100, 200,
    2,
  ).unwrap()
  let resource_id = 0x0000000200000007UL
  let resource = @scene.SceneResource::image(resource_id, metadata)
  let cover_bounds = metadata.fit_bounds(viewport, @scene.Cover).unwrap()
  let image = @scene.SceneItem::image(
    3,
    resource_id,
    1,
    cover_bounds,
    viewport,
    identity,
    0.75,
    None,
  ).unwrap()
  let snapshot = @scene.SceneSnapshot::new(viewport, 1.5, [resource], [], [
    image,
  ]).unwrap()
  match frame_data(snapshot) {
    Ok(_) => fail("image paint reached legacy quad serialization")
    Err(error) => {
      assert_eq(
        error.code().label(),
        @diagnostics.UnsupportedCapability.label(),
      )
      assert_eq(error.operation(), "present")
    }
  }
  let frame = mixed_frame_data(snapshot).unwrap()
  assert_eq(frame.abi, 5)
  assert_eq(frame.data.length(), 5 + 34)
  assert_eq(frame.data[5], 5.0)
  // Cover rect (0, -50, 100, 200) cropped to viewport (0, 0, 100, 100)
  assert_eq(frame.data[6], 0.0)
  assert_eq(frame.data[7], 0.0)
  assert_eq(frame.data[8], 100.0)
  assert_eq(frame.data[9], 100.0)
  assert_eq(frame.data[20], 0.75)
  assert_eq(frame.data[5 + 27], 7.0)
  assert_eq(frame.data[5 + 28], 2.0)
  assert_eq(frame.data[5 + 29], 1.0)
  assert_eq(frame.data[5 + 30], 0.0)
  assert_eq(frame.data[5 + 31], 0.25)
  assert_eq(frame.data[5 + 32], 1.0)
  assert_eq(frame.data[5 + 33], 0.75)
  assert_true(frame.text == b"")
  // Non-image legacy placeholder resources still fail closed.
  let legacy_res = @scene.SceneSnapshot::new(
    viewport,
    1.0,
    [@scene.SceneResource::new(9)],
    [],
    [],
  ).unwrap()
  assert_true(mixed_frame_data(legacy_res) is Err(_))
  // Upload preflight rejects mismatched byte length before FFI.
  let host : Host = { token: -1, stopped: true, }
  match host.upload_image(7UL, 0, 2, 2, b"\x00\x01\x02") {
    Ok(_) => fail("invalid upload length accepted")
    Err(error) => {
      assert_eq(error.code().label(), @diagnostics.InvalidInput.label())
      assert_eq(error.operation(), "upload_image")
    }
  }
}

///|
test "styled text runs serialize to ABI v6 with family and weight while legacy rejects" {
  let viewport = @primitives.Rect::new(0.0, 0.0, 200.0, 100.0).unwrap()
  let bounds = @primitives.Rect::new(5.0, 10.0, 80.0, 24.0).unwrap()
  let origin = @primitives.Point::new(6.0, 12.0).unwrap()
  let color = @primitives.Color::rgba(200, 210, 220, 255).unwrap()
  let identity = @scene.AffineTransform::identity()
  let styled = @scene.SceneItem::styled_text_run(
    4,
    bounds,
    origin,
    "Hi",
    "monospace",
    14.0,
    700,
    color,
    identity,
    0.9,
    None,
  ).unwrap()
  let snapshot = @scene.SceneSnapshot::new(viewport, 1.0, [], [], [styled]).unwrap()
  assert_true(frame_data(snapshot) is Err(_))
  let frame = mixed_frame_data(snapshot).unwrap()
  assert_eq(frame.abi, 6)
  assert_eq(frame.data.length(), 5 + 37)
  assert_eq(frame.data[5], 6.0)
  assert_eq(frame.data[5 + 20], 0.0)
  assert_eq(frame.data[5 + 21], 2.0)
  assert_eq(frame.data[5 + 22], 14.0)
  assert_eq(frame.data[5 + 23], 6.0)
  assert_eq(frame.data[5 + 24], 12.0)
  assert_eq(frame.data[5 + 34], 2.0)
  assert_eq(frame.data[5 + 35], 9.0)
  assert_eq(frame.data[5 + 36], 700.0)
  assert_true(frame.text == b"Himonospace")
}

///|
test "more than 256 text items serialize up to 4096 limit" {
  let viewport = @primitives.Rect::new(0.0, 0.0, 400.0, 300.0).unwrap()
  let bounds = @primitives.Rect::new(0.0, 0.0, 40.0, 16.0).unwrap()
  let color = @primitives.Color::rgba(255, 255, 255, 255).unwrap()
  let identity = @scene.AffineTransform::identity()
  let items : Array[@scene.SceneItem] = []
  for i = 0; i < 300; i = i + 1 {
    items.push(
      @scene.SceneItem::text(
        (i + 1).to_uint64(),
        bounds,
        "A",
        12.0,
        color,
        identity,
        1.0,
        None,
      ).unwrap(),
    )
  }
  let snapshot = @scene.SceneSnapshot::new(viewport, 1.0, [], [], items).unwrap()
  let frame = mixed_frame_data(snapshot).unwrap()
  assert_eq(frame.abi, 2)
  assert_eq(frame.data.length(), 5 + 300 * 23)
  assert_eq(frame.text.length(), 300)
}
