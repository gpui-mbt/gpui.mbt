///|
#derive(FromJson)
struct BoundsCase {
  id : String
  a : (Double, Double, Double, Double)
  b : (Double, Double, Double, Double)
}

///|
#derive(FromJson)
struct PointCase {
  id : String
  a : (Double, Double, Double, Double)
  point : (Double, Double)
}

///|
#derive(FromJson)
struct PixelsCase {
  id : String
  token : String
}

///|
#derive(FromJson)
struct EntityCase {
  id : String
  op : String
}

///|
struct Counter {
  count : Int32
}

///|
struct EntityProbe {
  app : @core.App
  mut entity : @core.Entity[Counter]?
}

///|
fn EntityProbe::new() -> EntityProbe {
  let app = @core.App::new().unwrap()
  app.start().unwrap()
  { app, entity: None, }
}

///|
fn EntityProbe::step(self : EntityProbe, op : String) -> Json {
  match op {
    "create" => {
      let entity = self.app.create_entity({ count: 42, }).unwrap()
      self.entity = Some(entity)
      Json::object({ "live": Json::boolean(entity.is_live()) })
    }
    "read" => {
      let entity = match self.entity {
        Some(entity) => entity
        None => abort("read before create")
      }
      Json::object({
        "count": Json::number(
          self.app.read(entity, c => c.count).unwrap().to_double(),
        ),
      })
    }
    "update" => {
      let entity = match self.entity {
        Some(entity) => entity
        None => abort("update before create")
      }
      self.app
      .update(entity, ctx => {
        match ctx.get() {
          Err(error) => Err(error)
          Ok(current) =>
            match ctx.set({ count: current.count + 1, }) {
              Err(error) => Err(error)
              Ok(_) => ctx.notify()
            }
        }
      })
      .unwrap()
      Json::object({
        "count": Json::number(
          self.app.read(entity, c => c.count).unwrap().to_double(),
        ),
      })
    }
    _ => abort("unknown entity operation: \{op}")
  }
}

///|
fn run_entity(rows : Array[Json]) -> Unit {
  let probe = EntityProbe::new()
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : EntityCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    results[c.id] = probe.step(c.op)
  }
  println(Json::object(results).stringify())
}

///|
fn rect(values : (Double, Double, Double, Double)) -> @primitives.Rect {
  let (x, y, width, height) = values
  @primitives.Rect::new(x, y, width, height).unwrap()
}

///|
fn pixels_value(token : String) -> Double {
  match token {
    "f32::MAX" => 3.4028234663852886e38
    "f32::MIN" => -3.4028234663852886e38
    "INFINITY" => @double.infinity
    "NEG_INFINITY" => @double.neg_infinity
    "NAN" => @double.not_a_number
    _ => try! @string.parse_double(token)
  }
}

///|
fn coordinates(r : @primitives.Rect) -> Json {
  Json::array(
    [r.left(), r.top(), r.size().width(), r.size().height()].map(v => {
      Json::number(v)
    }),
  )
}

///|
fn main {
  guard @env.args() is [.., family, input] else {
    abort("expected family and JSON array")
  }
  let rows : Array[Json] = try! @json.from_json(@json.parse(input))
  if family == "app-entity" {
    run_entity(rows)
  } else if family == "tab-stop" {
    run_tab_stop(rows)
  } else if family == "color-hex" {
    run_color_hex(rows)
  } else if family == "util-rounding" {
    run_util_rounding(rows)
  } else if family == "keymap-context" {
    run_keymap_context(rows)
  } else if family == "keymap-bindings" {
    run_keymap_bindings(rows)
  } else if family == "platform-window" {
    run_platform_window(rows)
  } else if family == "rgba-float" {
    run_rgba_float(rows)
  } else if family == "line-wrapper" || family == "line-wrap-assertions" {
    run_line_wrapper(rows)
  } else if family == "subscription-set" {
    run_subscription_set(rows)
  } else if family == "elements-a11y" {
    run_elements_a11y(rows)
  } else if family == "line-split" {
    run_line_split(rows)
  } else if family == "line-layout" {
    run_line_layout(rows)
  } else if family == "color-background" {
    run_color_background(rows)
  } else if family == "key-dispatch" {
    run_key_dispatch(rows)
  } else if family == "spring" {
    run_spring(rows)
  } else if family == "a11y-tree" {
    run_a11y_tree(rows)
  } else if family == "arena" {
    run_arena(rows)
  } else if family == "bounds-tree" {
    run_bounds_tree(rows)
  } else if family == "debug-overlay" {
    run_debug_overlay(rows)
  } else if family == "entity-map" {
    run_entity_map(rows)
  } else if family == "platform-atlas" {
    run_platform_atlas(rows)
  } else if family == "profiler-window" {
    run_profiler_window(rows)
  } else if family == "gestures" {
    run_gestures(rows)
  } else if family == "observer-subscriptions" {
    run_observers(rows)
  } else if family == "priority-queue" {
    run_priority_queue(rows)
  } else if family == "hang-incidents" {
    run_hang_incidents(rows)
  } else if family == "paint-scene" {
    run_paint_scene(rows)
  } else if family == "randomized-tree" {
    run_randomized_tree(rows)
  } else if family == "highlight-style" {
    run_highlight_style(rows)
  } else if family == "text-system" {
    run_text_system_model(rows)
  } else if family == "builder-helpers" {
    run_builder_helpers(rows)
  } else if family == "journal-ring" {
    run_journal_ring(rows)
  } else if family == "svg-fonts" {
    run_svg_fonts(rows)
  } else if family == "journal-writer" {
    run_journal_writer(rows)
  } else if family == "path-winding" {
    run_path_winding(rows)
  } else if family == "core-identity" {
    run_core_identity(rows)
  } else if family == "hang-boundaries" {
    run_hang_boundaries(rows)
  } else if family == "app-harness" {
    run_app_harness(rows)
  } else if family == "core-lifecycle" {
    run_core_lifecycle(rows)
  } else if family == "profiler-properties" {
    run_profiler_properties(rows)
  } else if family == "app-state" {
    run_app_state(rows)
  } else if family == "animation" {
    run_animation(rows)
  } else if family == "window-touch" {
    run_window_touch(rows)
  } else if family == "window-underline" {
    run_window_underline(rows)
  } else if family == "window-atlas" {
    run_window_atlas(rows)
  } else if family == "list-query" {
    run_list_query(rows)
  } else if family == "image-fit" {
    run_image_fit(rows)
  } else if family == "asset-cache" {
    run_asset_cache(rows)
  } else if family == "animation-timeline" {
    run_animation_timeline(rows)
  } else if family == "app-events" {
    run_app_events(rows)
  } else if family == "frame-pacing" {
    run_frame_pacing(rows)
  } else if family == "frame-loop" {
    run_frame_loop(rows)
  } else if family == "window-state" {
    run_window_state(rows)
  } else if family == "window-events" {
    run_window_events(rows)
  } else {
    let results : Map[String, Json] = Map([])
    for row in rows {
      let (id, value) = match family {
        "pixels-to-i32" => {
          let c : PixelsCase = try! @json.from_json(row)
          (c.id, Json::number(pixels_value(c.token).to_int().to_double()))
        }
        "bounds-contains" => {
          let c : PointCase = try! @json.from_json(row)
          let (x, y) = c.point
          (
            c.id,
            Json::boolean(
              rect(c.a).contains_pointer(@primitives.Point::new(x, y).unwrap()),
            ),
          )
        }
        "bounds-intersects" | "bounds-join" => {
          let c : BoundsCase = try! @json.from_json(row)
          let a = rect(c.a)
          let b = rect(c.b)
          (
            c.id,
            if family == "bounds-intersects" {
              Json::boolean(a.intersects(b))
            } else {
              Json::object({
                "join": coordinates(a.join(b).unwrap()),
                "union": coordinates(a.union(b).unwrap()),
              })
            },
          )
        }
        _ => abort("unknown family: \{family}")
      }
      guard !results.contains(id) else { abort("duplicate case id: \{id}") }
      results[id] = value
    }
    println(Json::object(results).stringify())
  }
}
