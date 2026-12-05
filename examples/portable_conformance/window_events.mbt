///|
#derive(FromJson)
struct WindowEventsCase {
  id : String
  op : String
}

///|
fn we_display_event(event : @testing_support.DisplayEvent) -> String {
  match event {
    @testing_support.DisplayAdded(id) => "added:\{id}"
    @testing_support.DisplayChanged(id) => "changed:\{id}"
    @testing_support.DisplayRemoved(id) => "removed:\{id}"
  }
}

///|
fn run_window_events(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WindowEventsCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "display_tracking" {
      let model = @testing_support.DisplayTrackingModel::new()
      model.connect_display(2, Some(120))
      model.move_window_to_display(2)
      let first = model.notifications()
      model.change_interval(2, Some(120))
      let unchanged = model.notifications().length()
      model.move_window_to_display(2)
      let same_move = model.notifications().length()
      model.change_interval(2, Some(144))
      model.change_interval(1, Some(120))
      model.remove_display(1)
      let notification_rows : Array[Json] = []
      for notification in model.notifications() {
        notification_rows.push(
          Json::array([
            match notification.display {
              Some(id) => Json::number(id.to_double())
              None => Json::null()
            },
            match notification.hertz {
              Some(hz) => Json::number(hz.to_double())
              None => Json::null()
            },
          ]),
        )
      }
      results[c.id] = Json::object({
        "first": Json::array(
          first.map(fn(notification) {
            Json::number(
              match notification.hertz {
                Some(hz) => hz.to_double()
                None => 0.0
              },
            )
          }),
        ),
        "unchanged": Json::number(unchanged.to_double()),
        "same_move": Json::number(same_move.to_double()),
        "notifications": Json::array(notification_rows),
        "events": Json::array(
          model
          .app_events()
          .map(fn(event) { Json::string(we_display_event(event)) }),
        ),
      })
    } else if c.op == "bounds_observer" {
      let model = @testing_support.BoundsOpenModel::new((800.0, 600.0))
      model.resize(400.0, 300.0)
      results[c.id] = Json::object({
        "opened": match model.opened_size() {
          Some(size) =>
            Json::array([Json::number(size.0), Json::number(size.1)])
          None => Json::null()
        },
      })
    } else if c.op == "native_close" {
      let model = @testing_support.NativeCloseModel::new([1])
      model.simulate_close(1)
      let before = model.contains(1)
      model.run_until_parked()
      results[c.id] = Json::object({
        "before": Json::boolean(before),
        "after": Json::boolean(model.contains(1)),
      })
    } else if c.op == "drag_cursor" {
      let model = @testing_support.DragCursorModel::new()
      model.mouse_down()
      model.start_drag()
      let during = model.cursor()
      model.mouse_up()
      model.draw()
      results[c.id] = Json::object({
        "during": Json::string(during),
        "after": Json::string(model.cursor()),
      })
    } else if c.op == "standalone_modifier_dispatch" {
      let model = @testing_support.PendingModifierModel::new()
      model.modifier_sequence(0)
      let first_pending = model.has_pending()
      model.advance(500)
      let at_500 = model.has_pending()
      model.modifier_sequence(500)
      let after_second = (model.has_pending(), model.action_count())
      model.advance(2500)
      model.run_until_parked()
      results[c.id] = Json::object({
        "first_pending": Json::boolean(first_pending),
        "at_500": Json::boolean(at_500),
        "after_second": Json::array([
          Json::boolean(after_second.0),
          Json::number(after_second.1.to_double()),
        ]),
        "final": Json::array([
          Json::boolean(model.has_pending()),
          Json::number(model.action_count().to_double()),
        ]),
      })
    } else if c.op == "standalone_modifier_timeout" {
      let model = @testing_support.PendingModifierModel::new()
      model.modifier_sequence(0)
      model.advance(2000)
      model.run_until_parked()
      let after_timeout = (model.has_pending(), model.action_count())
      model.modifier_sequence(2000)
      let second_pending = model.has_pending()
      model.modifier_sequence(2200)
      results[c.id] = Json::object({
        "after_timeout": Json::array([
          Json::boolean(after_timeout.0),
          Json::number(after_timeout.1.to_double()),
        ]),
        "second_pending": Json::boolean(second_pending),
        "final": Json::array([
          Json::boolean(model.has_pending()),
          Json::number(model.action_count().to_double()),
        ]),
      })
    } else {
      abort("unknown window events scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
