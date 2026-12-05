///|
fn sec_nan() -> Double {
  0.0 / 0.0
}

///|
fn sec_inf() -> Double {
  1.0 / 0.0
}

///|
fn sec_rect(w : Double, h : Double) -> @primitives.Rect {
  @primitives.Rect::new(0.0, 0.0, w, h).unwrap()
}

///|
fn sec_measure(
  doc : @text.TextDocument,
) -> Result[@text_layout.TextMeasurement, @text_field.TextFieldError] {
  let logical = sec_rect(100.0, 20.0)
  let carets : Array[@text_layout.CaretGeometry] = []
  let len = doc.utf16_length()
  let mut i = 0
  while i <= len {
    let x = i.to_double() * 8.0
    let r = @primitives.Rect::new(x, 0.0, 0.0, 20.0).unwrap()
    carets.push(@text_layout.CaretGeometry::new(i, true, r, r).unwrap())
    if i < len {
      let c = doc.text()[i].to_int()
      if c >= 0xD800 && c <= 0xDBFF {
        i += 2
      } else {
        i += 1
      }
    } else {
      i += 1
    }
  }
  Ok(
    @text_layout.TextMeasurement::new(doc, logical, logical, 16.0, 1, 0, carets).unwrap(),
  )
}

///|
fn sec_admit(
  _doc : @text.TextDocument,
  _m : @text_layout.TextMeasurement,
) -> Result[Unit, @text_field.TextFieldError] {
  Ok(())
}

///|
test "security boundary 1: geometry, numeric overflow, NaN, and Inf rejection" {
  let nan = sec_nan()
  let inf = sec_inf()
  assert_true(
    @primitives.Point::new(nan, 0.0) is Err(@primitives.NonFiniteValue),
  )
  assert_true(
    @primitives.Point::new(0.0, inf) is Err(@primitives.NonFiniteValue),
  )
  assert_true(
    @primitives.Size::new(-1.0, 10.0) is Err(@primitives.NegativeExtent),
  )
  assert_true(
    @primitives.Rect::new(1.0e308, 0.0, 1.0e308, 10.0)
    is Err(@primitives.BoundsOverflow),
  )
  assert_true(
    @primitives.Color::rgba(256, 0, 0, 255)
    is Err(@primitives.ChannelOutOfRange),
  )
  assert_true(
    @primitives.Color::rgba(0, -1, 0, 255) is Err(@primitives.ChannelOutOfRange),
  )
  assert_true(
    @primitives.FloatColor::rgba(nan, 0.0, 0.0, 1.0)
    is Err(@primitives.InvalidChannel),
  )

  assert_true(
    @scene.AffineTransform::new(1.0, 0.0, 0.0, 1.0, nan, 0.0)
    is Err(@scene.NonFiniteTransform),
  )
  assert_true(
    @scene.AffineTransform::new(inf, 0.0, 0.0, 1.0, 0.0, 0.0)
    is Err(@scene.NonFiniteTransform),
  )

  let scroll = @element.ScrollState::new(
    @primitives.Size::new(50.0, 50.0).unwrap(),
    @primitives.Size::new(200.0, 200.0).unwrap(),
  )
  assert_true(scroll.scroll_by(nan, 0.0) is Err(@element.NonFiniteValue))
  assert_true(scroll.scroll_to(0.0, inf) is Err(@element.NonFiniteValue))

  assert_true(@element.DragGesture::new(-1.0) is Err(@element.InvalidThreshold))
  assert_true(@element.DragGesture::new(nan) is Err(@element.InvalidThreshold))
  assert_true(
    @element.DragGesture::new(1_000_001.0) is Err(@element.InvalidThreshold),
  )

  let zero = @primitives.Size::new(0.0, 0.0).unwrap()
  let auto = @layout.Dimension::auto()
  let item = @layout.FlexItem::new(1UL, auto, auto, zero)
  assert_true(item.with_flex(-0.5, 1.0) is Err(@layout.NegativeValue))
  assert_true(item.with_flex(nan, 1.0) is Err(@layout.NonFiniteValue))
  assert_true(
    item.with_main_limits(20.0, Some(10.0)) is Err(@layout.InvalidMinMax),
  )
  assert_true(
    @layout.FlexTreeStyle::new(@layout.FlowDirection::row()).with_gap(-1.0)
    is Err(@layout.NegativeValue),
  )
}

///|
test "security boundary 2: untrusted text, image bounds, and allocation caps" {
  // Lone UTF-16 surrogate rejected; split surrogate and split UTF-8 rejected.
  let doc = @text.TextDocument::new("a😀b").unwrap()
  assert_true(
    doc.slice(@text.TextRange::new(0, 2).unwrap()) is Err(@text.SplitSurrogate),
  )
  assert_true(doc.utf8_offset(2) is Err(@text.SplitSurrogate))
  assert_true(doc.utf16_offset(2) is Err(@text.SplitUtf8))
  assert_true(@text.TextRange::new(-1, 0) is Err(@text.NegativeOffset))
  assert_true(@text.TextRange::new(2, 1) is Err(@text.ReversedRange))
  assert_true(
    doc.slice(@text.TextRange::new(0, 99).unwrap()) is Err(@text.OutOfBounds),
  )

  // SceneItem::text rejects oversized text (> 65_536) and out-of-range font sizes.
  let bounds = sec_rect(100.0, 20.0)
  let color = @primitives.Color::rgba(0, 0, 0, 255).unwrap()
  let id_tf = @scene.AffineTransform::identity()
  let too_long = String::make(65537, 'x')
  assert_true(
    @scene.SceneItem::text(1UL, bounds, too_long, 12.0, color, id_tf, 1.0, None)
    is Err(@scene.TextTooLong),
  )
  assert_true(
    @scene.SceneItem::text(1UL, bounds, "ok", 0.0, color, id_tf, 1.0, None)
    is Err(@scene.InvalidFontSize),
  )
  assert_true(
    @scene.SceneItem::text(1UL, bounds, "ok", 1025.0, color, id_tf, 1.0, None)
    is Err(@scene.InvalidFontSize),
  )

  // ImageData enforces SHA-256 identity format, dimensions, frame counts, and pixel caps.
  let valid_sha = String::make(64, 'a')
  assert_true(
    @scene.ImageData::new("not-sha", 10, 10, 1) is Err(@scene.InvalidIdentity),
  )
  assert_true(
    @scene.ImageData::new(valid_sha, 0, 10, 1) is Err(@scene.InvalidDimensions),
  )
  assert_true(
    @scene.ImageData::new(valid_sha, 16385, 1, 1)
    is Err(@scene.InvalidDimensions),
  )
  assert_true(
    @scene.ImageData::new(valid_sha, 10, 10, 257)
    is Err(@scene.InvalidDimensions),
  )
  // 16384 * 16384 = 268,435,456 > 16,777,216 pixel cap.
  assert_true(
    @scene.ImageData::new(valid_sha, 16384, 16384, 1)
    is Err(@scene.InvalidDimensions),
  )
  let ok_img = @scene.ImageData::new(valid_sha, 16, 16, 2).unwrap()
  let img_res = @scene.SceneResource::image(10UL, ok_img)
  let img_item = @scene.SceneItem::image(
    1UL,
    10UL,
    5,
    bounds,
    bounds,
    id_tf,
    1.0,
    None,
  ).unwrap()
  assert_true(
    @scene.SceneSnapshot::new(bounds, 1.0, [img_res], [], [img_item])
    is Err(@scene.InvalidImage(@scene.InvalidFrame)),
  )

  // Accessibility enforces node caps, name/value caps, and valid selections.
  let ax = @accessibility.AccessibilityModel::new().unwrap()
  let long_name = String::make(@accessibility.max_name_units + 1, 'n')
  let bad_root = @accessibility.NodeSpec::new(
    1UL,
    None,
    @accessibility.Window,
    long_name,
    bounds,
  )
  assert_true(ax.publish([bad_root]) is Err(@accessibility.NameTooLong))
}

///|
test "security boundary 3: malformed MCP, capability, and default-deny host services" {
  // Duplicate JSON keys rejected cleanly.
  assert_false(@mcp.validate_unique_json_keys("{\"a\":1,\"a\":2}"))
  assert_true(@mcp.validate_unique_json_keys("{\"a\":1,\"b\":2}"))

  // Capability schemas/values reject non-finite numbers and malformed descriptors.
  assert_true(
    @capability.Value::number(sec_nan()).validate_transport() is Err(_),
  )
  assert_true(
    @capability.Descriptor::new(
      "",
      "bad",
      "Bad",
      @capability.Query,
      @capability.Schema::unit(),
      @capability.Schema::unit(),
      @capability.ReadOnly,
      true,
      @capability.External,
      None,
      1,
    )
    is Err(_),
  )

  // MCP protocol server rejects malformed JSON and unknown tools without crashing.
  let reg = @capability.Registry::new()
  let server = @mcp.ProtocolServer::new(@mcp.Adapter::new(reg))
  let bad_json = server.handle_line("{not-valid-json").unwrap()
  assert_true(bad_json.contains("-32700"))
  let dup_keys = server
    .handle_line("{\"jsonrpc\":\"2.0\",\"id\":1,\"id\":2,\"method\":\"ping\"}")
    .unwrap()
  assert_true(dup_keys.contains("-32700"))
  let unknown_tool = server
    .handle_line(
      "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/call\",\"params\":{\"name\":\"missing\",\"arguments\":{}}}",
    )
    .unwrap()
  assert_true(unknown_tool.contains("error"))

  // Host service bridge is default-deny for unadvertised capabilities and rejects stale scopes/requests.
  let bridge = @host_services.ServiceBridge::new([]).unwrap()
  let scope = bridge.new_scope().unwrap()
  assert_true(
    bridge.request(
      scope,
      @host_services.FileReadText,
      @capability.Value::unit(),
    )
    is Err(_),
  )
  let scoped_bridge = @host_services.ServiceBridge::new([
    @host_services.ServiceCapability::new(
      @host_services.Clipboard,
      @host_services.Available,
    ),
  ]).unwrap()
  let s2 = scoped_bridge.new_scope().unwrap()
  let req_id = scoped_bridge
    .request(s2, @host_services.ClipboardReadText, @capability.Value::unit())
    .unwrap()
  assert_true(scoped_bridge.destroy_scope(s2))
  // Completion for a destroyed scope must be rejected as stale.
  assert_false(
    scoped_bridge.complete(req_id, s2, Ok(@capability.Value::string("secret"))),
  )
  assert_eq(scoped_bridge.drain_completions().length(), 0)
}

///|
test "security boundary 4: recursion depth caps, integer overflow, and EventIngress limits" {
  // Layout tree rejects depth > MAX_FLEX_TREE_DEPTH (64).
  let zero = @primitives.Size::new(0.0, 0.0).unwrap()
  let auto = @layout.Dimension::auto()
  let col = @layout.FlexTreeStyle::new(@layout.FlowDirection::column())
  let nodes : Array[@layout.FlexTreeNode] = []
  let mut parent = 1UL
  for depth = 0; depth <= @layout.MAX_FLEX_TREE_DEPTH; depth = depth + 1 {
    let id = (depth + 2).to_uint64()
    nodes.push(
      @layout.FlexTreeNode::new(
        @layout.FlexItem::new(id, auto, auto, zero),
        parent,
      ).with_children(col),
    )
    parent = id
  }
  assert_true(
    @layout.layout_flex_tree(
      1UL,
      @primitives.Size::new(100.0, 100.0).unwrap(),
      col,
      nodes,
    )
    is Err(@layout.TreeTooDeep),
  )

  // Element declarative tree rejects depth > MAX_ELEMENT_DEPTH (64).
  let mut deep = @element.Element::new(
    @layout.FlexItem::new(999UL, auto, auto, zero),
  )
  for d = 0; d < @element.MAX_ELEMENT_DEPTH; d = d + 1 {
    let id = (d + 2).to_uint64()
    deep = @element.Element::new(@layout.FlexItem::new(id, auto, auto, zero))
      .with_children_style(col)
      .with_child(deep)
  }
  let root = @element.Element::root(1UL, col).with_child(deep)
  assert_true(
    root.request_layout(@primitives.Size::new(100.0, 100.0).unwrap())
    is Err(@element.TreeTooDeep),
  )

  // Core clock advance overflow and negative scheduler budget rejected.
  let app = @core.App::new().unwrap()
  app.start().unwrap()
  assert_true(app.advance_time_by(100UL) is Ok(_))
  assert_true(app.advance_time_by(0xffff_ffff_ffff_ffffUL) is Err(_))
  assert_true(app.run_ready(-1) is Err(_))

  // EventIngress rejects invalid scales and closed queues.
  let ingress = @platform.EventIngress::new(@platform.WindowId::new(1L))
  assert_true(
    ingress.enqueue(@platform.Wake, 0.0) is Err(@platform.InvalidScale),
  )
  assert_true(
    ingress.enqueue(@platform.Wake, sec_nan()) is Err(@platform.InvalidScale),
  )
  ingress.close()
  assert_true(ingress.enqueue(@platform.Wake, 1.0) is Err(@platform.Closed))
}

///|
test "security boundary 5: callback lifetime, reentrancy, ownership, and stale generations" {
  let app1 = @core.App::new().unwrap()
  let app2 = @core.App::new().unwrap()
  app1.start().unwrap()
  app2.start().unwrap()
  let e1 = app1.create_entity(10).unwrap()
  let e2 = app2.create_entity(20).unwrap()

  // Wrong-app isolation.
  assert_true(app1.read(e2, v => v) is Err(_))
  assert_true(app1.destroy_entity(e2) is Err(_))

  // Expired Context[T] and reentrancy inside update callbacks.
  let leaked_ctx : Ref[@core.Context[Int32]?] = Ref(None)
  let reentrant_read_ok = Ref(false)
  let reentrant_update_ok = Ref(false)
  let reentrant_destroy_ok = Ref(false)
  let reentrant_drain_ok = Ref(false)
  let reentrant_advance_ok = Ref(false)
  app1
  .update(e1, ctx => {
    leaked_ctx.val = Some(ctx)
    if app1.read(e1, v => v) is Err(err) {
      reentrant_read_ok.val = err.code() is @diagnostics.ReentrantUpdate
    }
    if app1.update(e1, _ => Ok(())) is Err(err) {
      reentrant_update_ok.val = err.code() is @diagnostics.ReentrantUpdate
    }
    if app1.destroy_entity(e1) is Err(err) {
      reentrant_destroy_ok.val = err.code() is @diagnostics.ReentrantUpdate
    }
    if app1.run_ready(1) is Err(err) {
      reentrant_drain_ok.val = err.code() is @diagnostics.ReentrantUpdate
    }
    if app1.advance_time_by(1UL) is Err(err) {
      reentrant_advance_ok.val = err.code() is @diagnostics.ReentrantUpdate
    }
    Ok(())
  })
  .unwrap()
  assert_true(reentrant_read_ok.val)
  assert_true(reentrant_update_ok.val)
  assert_true(reentrant_destroy_ok.val)
  assert_true(reentrant_drain_ok.val)
  assert_true(reentrant_advance_ok.val)
  assert_true(leaked_ctx.val.unwrap().get() is Err(_))

  // Expired TaskContext outside callback.
  let leaked_task_ctx : Ref[@core.TaskContext?] = Ref(None)
  let _ = app1
    .dispatch(tctx => {
      leaked_task_ctx.val = Some(tctx)
      Ok(())
    })
    .unwrap()
  ignore(app1.run_ready(8).unwrap())
  assert_true(leaked_task_ctx.val.unwrap().is_cancel_requested() is Err(_))

  // AppLifetime revocation invalidates capability registry immediately.
  let owned_reg = @capability.Registry::new_owned(app1).unwrap()
  let desc = @capability.Descriptor::new(
    "test.op",
    "test_op",
    "Test Op",
    @capability.Query,
    @capability.Schema::unit(),
    @capability.Schema::unit(),
    @capability.ReadOnly,
    true,
    @capability.External,
    None,
    1,
  ).unwrap()
  let cap = @capability.TypedCapability::new(
    desc,
    _ => Ok(()),
    _ => Ok(@capability.Value::unit()),
    _ => Ok(()),
    () => Ok(()),
    _ => Ok(()),
  )
  owned_reg.register(cap).unwrap()
  let gui = cap.gui_binding()
  assert_true(gui.trigger(()) is Ok(_))
  app1.request_stop().unwrap()
  assert_false(owned_reg.is_alive())
  assert_true(gui.trigger(()) is Err(_))

  // Rebuilt ElementTree lineage rejects stale FocusOwner even with identical IDs.
  let box = sec_rect(50.0, 50.0)
  let nodes = [@element.ElementNode::new(1UL, None, box).with_focusable(true)]
  let t1 = @element.ElementTree::new(nodes).unwrap().with_focus(1UL).unwrap()
  let stale_owner = t1.focus_owner().unwrap()
  let t2 = @element.ElementTree::new(nodes).unwrap()
  assert_true(t2.with_focus_owner(stale_owner) is Err(@element.UnknownElement))

  // TextSession rejects stale targets after a state transition.
  let win = @platform.WindowId::new(1L)
  let doc = @text.TextDocument::new("hi").unwrap()
  let field = @text_field.TextField::new(
      1UL,
      sec_rect(100.0, 32.0),
      14.0,
      doc,
      sec_measure,
      sec_admit,
    )
    .unwrap()
    .with_focus(true)
    .unwrap()
  let session = @text_session.TextSession::new(win, 1UL, field).unwrap()
  let target1 = session.target().unwrap()
  let _ = session
    .apply_batch(
      target1,
      [@text_session.SessionOperation::Insert("!")],
      sec_measure,
      sec_admit,
    )
    .unwrap()
  // Replaying the same stale target must fail.
  assert_true(
    session.apply_batch(
      target1,
      [@text_session.SessionOperation::Insert("?")],
      sec_measure,
      sec_admit,
    )
    is Err(_),
  )
}
