///|
extern "C" fn now_ns() -> Int64 = "gpui_bench_now_ns"

///|
fn bench_size(w : Double, h : Double) -> @primitives.Size {
  @primitives.Size::new(w, h).unwrap()
}

///|
fn bench_rect(
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> @primitives.Rect {
  @primitives.Rect::new(x, y, w, h).unwrap()
}

///|
fn bench_color(r : Int32, g : Int32, b : Int32, a : Int32) -> @primitives.Color {
  @primitives.Color::rgba(r, g, b, a).unwrap()
}

///|
fn parse_positive_int(raw : String) -> Int32? {
  if raw.length() == 0 {
    return None
  }
  let mut acc = 0
  for ch in raw {
    let code = ch.to_int()
    if code < 48 || code > 57 {
      return None
    }
    acc = acc * 10 + (code - 48)
  }
  if acc <= 0 {
    None
  } else {
    Some(acc)
  }
}

///|
fn bench_layout_large_tree() -> Int64 {
  let root_style = @layout.FlexTreeStyle::new(@layout.FlowDirection::column())
  let row_style = @layout.FlexTreeStyle::new(@layout.FlowDirection::row())
  let nodes : Array[@layout.FlexTreeNode] = []
  let mut next_id = 2UL
  let mut g = 0
  while g < 16 {
    let gid = next_id
    next_id += 1UL
    let gitem = @layout.FlexItem::new(
      gid,
      @layout.Dimension::points(1024.0).unwrap(),
      @layout.Dimension::auto(),
      bench_size(0.0, 0.0),
    )
    nodes.push(@layout.FlexTreeNode::new(gitem, 1UL).with_children(row_style))
    let mut c = 0
    while c < 31 {
      let lid = next_id
      next_id += 1UL
      let litem = @layout.FlexItem::new(
        lid,
        @layout.Dimension::points(28.0).unwrap(),
        @layout.Dimension::points(20.0).unwrap(),
        bench_size(28.0, 20.0),
      )
      nodes.push(@layout.FlexTreeNode::new(litem, gid))
      c += 1
    }
    g += 1
  }
  let laid = @layout.layout_flex_tree(
    1UL,
    bench_size(1024.0, 768.0),
    root_style,
    nodes,
  ).unwrap()
  laid.items().length().to_int64()
}

///|
fn bench_layout_auto_nested() -> Int64 {
  let col_style = @layout.FlexTreeStyle::new(@layout.FlowDirection::column())
  let row_style = @layout.FlexTreeStyle::new(@layout.FlowDirection::row())
  let nodes : Array[@layout.FlexTreeNode] = []
  let mut next_id = 2UL
  let mut chain = 0
  while chain < 12 {
    let mut parent = 1UL
    let mut depth = 0
    while depth < 6 {
      let nid = next_id
      next_id += 1UL
      let item = @layout.FlexItem::new(
        nid,
        @layout.Dimension::auto(),
        @layout.Dimension::auto(),
        bench_size(12.0, 12.0),
      )
      let style = if depth % 2 == 0 { row_style } else { col_style }
      nodes.push(@layout.FlexTreeNode::new(item, parent).with_children(style))
      // Add sibling leaf at each nesting depth to stress auto-intrinsic memoization.
      let leaf_id = next_id
      next_id += 1UL
      let leaf = @layout.FlexItem::new(
        leaf_id,
        @layout.Dimension::auto(),
        @layout.Dimension::auto(),
        bench_size(40.0 + depth.to_double(), 18.0),
      )
      nodes.push(@layout.FlexTreeNode::new(leaf, nid))
      parent = nid
      depth += 1
    }
    chain += 1
  }
  let laid = @layout.layout_flex_tree(
    1UL,
    bench_size(1280.0, 960.0),
    col_style,
    nodes,
  ).unwrap()
  let mut sum = laid.items().length().to_int64()
  for b in laid.items() {
    sum += b.bounds().size().width().to_int64()
  }
  sum
}

///|
fn bench_scene_steady_frame() -> Int64 {
  let viewport = bench_rect(0.0, 0.0, 1280.0, 720.0)
  let builder = @scene.SceneBuilder::new(viewport, 2.0).unwrap()
  ignore(builder.clip([viewport]).unwrap())
  let mut i = 0
  while i < 256 {
    let x = (i % 16).to_double() * 75.0 + 4.0
    let y = (i / 16).to_double() * 42.0 + 4.0
    let rect = bench_rect(x, y, 68.0, 34.0)
    ignore(builder.quad(rect, bench_color(24 + i % 180, 80, 160, 255)).unwrap())
    if i % 8 == 0 {
      builder.border(rect, 1.0, bench_color(255, 255, 255, 200)).unwrap()
    }
    i += 1
  }
  let snap = builder.snapshot().unwrap()
  let json = snap.canonical_json()
  snap.items().length().to_int64() + json.length().to_int64()
}

///|
fn bench_core_entity_churn() -> Int64 {
  let app = @core.App::new().unwrap()
  app.start().unwrap()
  let anchor = app.create_entity(0).unwrap()
  let count = Ref(0L)
  let entities : Array[@core.Entity[Int32]] = []
  let mut i = 0
  while i < 500 {
    let e = app.create_entity(i).unwrap()
    app
    .update(anchor, fn(ctx) {
      ignore(
        ctx
        .observe(e, fn(_c) {
          count.val += 1L
          Ok(())
        })
        .unwrap(),
      )
      Ok(())
    })
    .unwrap()
    app
    .update(e, fn(ctx) {
      ctx.set(ctx.get().unwrap() + 1).unwrap()
      ctx.notify().unwrap()
      Ok(())
    })
    .unwrap()
    entities.push(e)
    i += 1
  }
  ignore(app.run_ready(2000).unwrap())
  for e in entities {
    app.destroy_entity(e).unwrap()
  }
  ignore(app.run_ready(2000).unwrap())
  app.destroy_entity(anchor).unwrap()
  ignore(app.run_ready(16).unwrap())
  app.request_stop().unwrap()
  count.val + entities.length().to_int64()
}

///|
fn bench_core_scheduler_churn() -> Int64 {
  let app = @core.App::new().unwrap()
  app.start().unwrap()
  let executed = Ref(0L)
  let mut i = 0
  while i < 500 {
    if i % 2 == 0 {
      let t = app
        .dispatch(fn(tc) {
          if !tc.is_cancel_requested().unwrap() {
            executed.val += 1L
          }
          Ok(())
        })
        .unwrap()
      if i % 4 == 0 {
        ignore(t.cancel())
      }
    } else {
      let delay = (i % 25).to_uint64() * 4UL
      let t = app
        .schedule_after(delay, fn(tc) {
          if !tc.is_cancel_requested().unwrap() {
            executed.val += 1L
          }
          Ok(())
        })
        .unwrap()
      if i % 3 == 0 {
        ignore(t.cancel())
      }
    }
    i += 1
  }
  let mut step = 0
  while step < 12 {
    app.advance_time_by(10UL).unwrap()
    ignore(app.run_ready(2000).unwrap())
    step += 1
  }
  app.request_stop().unwrap()
  executed.val
}

///|
fn bench_text_multilingual_edit() -> Int64 {
  let seed = StringBuilder()
  let mut k = 0
  while k < 32 {
    seed.write_string("hello日本語😀")
    k += 1
  }
  let mut doc = @text.TextDocument::new(seed.to_string()).unwrap()
  let mut acc = 0L
  let mut step = 0
  while step < 40 {
    let len = doc.utf16_length()
    let pos = step * 7 % (if len > 1 { len } else { 1 })
    let u8 = doc.utf8_offset(pos).unwrap_or(0)
    let u16 = doc.utf16_offset(u8).unwrap_or(0)
    acc += u16.to_int64()
    let end = if u16 + 2 <= len { u16 + 2 } else { len }
    let r = @text.TextRange::new(u16, end).unwrap()
    let sliced = doc.slice(r).unwrap_or("")
    acc += sliced.length().to_int64()
    doc = doc.with_selection(@text.TextSelection::new(0, 0).unwrap()).unwrap()
    let comp = @text.TextComposition::begin(
      doc,
      @text.TextRange::new(0, 0).unwrap(),
    ).unwrap()
    let comp = comp
      .update("かな", @text.TextSelection::new(2, 2).unwrap())
      .unwrap()
    let committed = comp.commit("漢").unwrap()
    doc = committed.document()
    acc += doc.utf8_length().unwrap().to_int64()
    step += 1
  }
  acc
}

///|
fn bench_workload_names() -> Array[String] {
  [
    "layout.large_tree", "layout.auto_nested", "scene.steady_frame", "core.entity_churn",
    "core.scheduler_churn", "text.multilingual_edit",
  ]
}

///|
fn run_named_workload(name : String) -> Int64 {
  match name {
    "layout.large_tree" => bench_layout_large_tree()
    "layout.auto_nested" => bench_layout_auto_nested()
    "scene.steady_frame" => bench_scene_steady_frame()
    "core.entity_churn" => bench_core_entity_churn()
    "core.scheduler_churn" => bench_core_scheduler_churn()
    "text.multilingual_edit" => bench_text_multilingual_edit()
    _ => abort("unknown benchmark workload: " + name)
  }
}

///|
fn format_workload_json(
  name : String,
  warmup : Int32,
  samples_ns : Array[Int64],
  checksum : Int64,
) -> String {
  let sb = StringBuilder()
  sb.write_string("{\"workload\":\"")
  sb.write_string(name)
  sb.write_string("\",\"warmup\":")
  sb.write_string(warmup.to_string())
  sb.write_string(",\"samples_ns\":[")
  for i = 0; i < samples_ns.length(); i = i + 1 {
    if i > 0 {
      sb.write_char(',')
    }
    sb.write_string(samples_ns[i].to_string())
  }
  sb.write_string("],\"checksum\":")
  sb.write_string(checksum.to_string())
  sb.write_char('}')
  sb.to_string()
}

///|
fn measure_workload(
  name : String,
  warmup : Int32,
  samples : Int32,
) -> (Array[Int64], Int64) {
  let mut checksum = 0L
  let mut w = 0
  while w < warmup {
    checksum = checksum ^ run_named_workload(name)
    w += 1
  }
  let out : Array[Int64] = []
  let mut s = 0
  while s < samples {
    let start = now_ns()
    let val = run_named_workload(name)
    let end = now_ns()
    checksum = checksum + val
    let elapsed = if start >= 0L && end >= start { end - start } else { -1L }
    out.push(elapsed)
    s += 1
  }
  (out, checksum)
}

///|
fn main {
  let args = @env.args()
  let mut samples = 30
  let mut warmup = 5
  let mut filter : String? = None
  let mut i = 1
  while i < args.length() {
    match args[i] {
      "--samples" =>
        if i + 1 < args.length() {
          match parse_positive_int(args[i + 1]) {
            Some(v) => samples = v
            None => abort("invalid --samples value")
          }
          i += 2
        } else {
          abort("missing value for --samples")
        }
      "--warmup" =>
        if i + 1 < args.length() {
          match parse_positive_int(args[i + 1]) {
            Some(v) => warmup = v
            None => abort("invalid --warmup value")
          }
          i += 2
        } else {
          abort("missing value for --warmup")
        }
      "--workload" =>
        if i + 1 < args.length() {
          filter = Some(args[i + 1])
          i += 2
        } else {
          abort("missing value for --workload")
        }
      other => abort("unknown argument: " + other)
    }
  }
  let names = match filter {
    Some(only) => [only]
    None => bench_workload_names()
  }
  for name in names {
    let (samples_ns, checksum) = measure_workload(name, warmup, samples)
    println(format_workload_json(name, warmup, samples_ns, checksum))
  }
}
