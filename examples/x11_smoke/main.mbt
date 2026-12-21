///|
struct SubmittedFrame {
  gen : Int32
  width : Int32
  height : Int32
}

///|
fn[T] required(result : Result[T, @diagnostics.FrameworkError]) -> T {
  match result {
    Ok(value) => value
    Err(error) => abort("\{error.operation()}: \{error.code().label()}")
  }
}

///|
fn quad_scene(
  width : Int32,
  height : Int32,
  scale : Double,
  accent_r : Int32,
  accent_g : Int32,
  accent_b : Int32,
) -> @scene.SceneSnapshot {
  let viewport = match
    @primitives.Rect::new(0.0, 0.0, width.to_double(), height.to_double()) {
    Ok(value) => value
    Err(_) => abort("viewport")
  }
  let accent_bounds = match
    @primitives.Rect::new(
      24.0,
      24.0,
      width.to_double() / 2.0,
      height.to_double() / 2.0,
    ) {
    Ok(value) => value
    Err(_) => abort("accent bounds")
  }
  let background = match @primitives.Color::rgba(24, 28, 36, 255) {
    Ok(value) => value
    Err(_) => abort("background")
  }
  let accent = match
    @primitives.Color::rgba(accent_r, accent_g, accent_b, 255) {
    Ok(value) => value
    Err(_) => abort("accent")
  }
  let scene = @scene.Scene::new([
    @scene.PaintCommand::quad(1, viewport, background),
    @scene.PaintCommand::quad(2, accent_bounds, accent),
  ])
  match scene.snapshot_v1(viewport, scale) {
    Ok(value) => value
    Err(_) => abort("scene")
  }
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
fn main {
  let args = @env.args()
  let mut verify_mode = false
  let mut max_ticks : Int32? = None
  let mut i = 1
  while i < args.length() {
    match args[i] {
      "--verify" => {
        verify_mode = true
        i += 1
      }
      "--max-ticks" =>
        if i + 1 < args.length() {
          match parse_positive_int(args[i + 1]) {
            Some(v) => max_ticks = Some(v)
            None => abort("invalid --max-ticks value")
          }
          i += 2
        } else {
          abort("missing value for --max-ticks")
        }
      other => abort("unknown argument: " + other)
    }
  }
  if verify_mode && max_ticks is None {
    // Bound automated verification runs (~30s at 100ms dispatch timeout).
    max_ticks = Some(300)
  }

  let host = required(@native.Host::start())
  required(host.require_capability(@platform.NativeWindow))
  required(host.require_capability(@platform.QuadFrames))
  required(host.require_capability(@platform.PointerKeyboard))
  let window = required(
    host.create_window(480, 280, "gpui.mbt X11 native smoke"),
  )
  let win_id = window.value()
  let mut width = 480
  let mut height = 280
  let mut scale = 1.0
  let mut dirty = true
  let mut waiting_for_frame = false
  let mut next_gen = 0
  let in_flight : Array[SubmittedFrame] = []
  let mut in_flight_head = 0
  let mut frames = 0
  let mut ticks = 0
  let mut runtime_error : String? = None
  let mut saw_initial_frame = false
  let mut saw_pointer = false
  let mut saw_resize = false
  let mut resized_width = 0
  let mut resized_height = 0
  let mut resize_min_gen = 0
  let mut saw_post_resize_frame = false
  let mut saw_char_key = false
  let mut saw_escape = false
  let mut accent_r = 64
  let mut accent_g = 160
  let mut accent_b = 240
  println("GPUI_X11_SMOKE started window=\{win_id} width=480 height=280")
  while host.state() == @native.Running && runtime_error is None {
    if max_ticks is Some(limit) && ticks >= limit {
      runtime_error = Some("deadline exceeded before clean Escape exit")
      ignore(host.request_exit())
      break
    }
    ticks += 1
    match host.dispatch(100) {
      Err(error) => {
        runtime_error = Some("\{error.operation()}: \{error.code().label()}")
        ignore(host.request_exit())
      }
      Ok(events) =>
        for event in events {
          if event.window() != window {
            println(
              "GPUI_X11_SMOKE ignored_window window=\{event.window().value()} expected=\{win_id}",
            )
            continue
          }
          scale = event.scale()
          match event.kind() {
            @platform.Resized(width=w, height=h) => {
              let next_w = w.to_int()
              let next_h = h.to_int()
              let changed = next_w != width || next_h != height
              width = next_w
              height = next_h
              dirty = true
              if changed && saw_initial_frame {
                saw_resize = true
                resized_width = width
                resized_height = height
                resize_min_gen = next_gen + 1
              }
              println(
                "GPUI_X11_SMOKE resized window=\{win_id} seq=\{event.sequence()} width=\{width} height=\{height}",
              )
            }
            @platform.ScaleChanged => dirty = true
            @platform.FrameCompleted => {
              waiting_for_frame = false
              frames += 1
              let completed_frame = if in_flight_head < in_flight.length() {
                let item = in_flight[in_flight_head]
                in_flight_head += 1
                item
              } else {
                { gen: 0, width, height, }
              }
              if !saw_initial_frame &&
                completed_frame.gen > 0 &&
                completed_frame.width == 480 &&
                completed_frame.height == 280 {
                saw_initial_frame = true
              }
              if saw_resize &&
                completed_frame.gen >= resize_min_gen &&
                completed_frame.width == resized_width &&
                completed_frame.height == resized_height {
                saw_post_resize_frame = true
              }
              println(
                "GPUI_X11_SMOKE frame window=\{win_id} seq=\{event.sequence()} completed=\{frames} gen=\{completed_frame.gen} width=\{completed_frame.width} height=\{completed_frame.height}",
              )
            }
            @platform.CloseRequested => {
              println("GPUI_X11_SMOKE close_requested window=\{win_id}")
              ignore(host.request_exit())
            }
            @platform.Input(input) =>
              match input {
                @primitives.PointerButtonPressed(
                  position~,
                  button=@primitives.Primary,
                  ..
                ) => {
                  saw_pointer = true
                  accent_r = 240
                  accent_g = 140
                  accent_b = 64
                  dirty = true
                  println(
                    "GPUI_X11_SMOKE pointer_press window=\{win_id} seq=\{event.sequence()} x=\{position.x()} y=\{position.y()}",
                  )
                }
                @primitives.KeyPressed(key=@primitives.Escape, ..) => {
                  saw_escape = true
                  println(
                    "GPUI_X11_SMOKE key window=\{win_id} seq=\{event.sequence()} escape",
                  )
                  ignore(host.request_exit())
                }
                @primitives.KeyPressed(key=@primitives.Character(value), ..) => {
                  saw_char_key = true
                  accent_r = 96
                  accent_g = 216
                  accent_b = 128
                  dirty = true
                  println(
                    "GPUI_X11_SMOKE key window=\{win_id} seq=\{event.sequence()} character=\{value}",
                  )
                }
                _ => ()
              }
            _ => ()
          }
        }
    }
    if dirty && !waiting_for_frame && host.state() == @native.Running {
      let submitted_width = width
      let submitted_height = height
      let scene = quad_scene(
        submitted_width, submitted_height, scale, accent_r, accent_g, accent_b,
      )
      match host.present(window, scene) {
        Ok(_) => {
          next_gen += 1
          in_flight.push({
            gen: next_gen,
            width: submitted_width,
            height: submitted_height,
          })
          dirty = false
          println(
            "GPUI_X11_SMOKE presented window=\{win_id} gen=\{next_gen} width=\{submitted_width} height=\{submitted_height}",
          )
        }
        Err(error) =>
          if error.code() is @diagnostics.Busy {
            waiting_for_frame = true
            println(
              "GPUI_X11_SMOKE busy window=\{win_id} width=\{submitted_width} height=\{submitted_height}",
            )
          } else {
            runtime_error = Some(
              "\{error.operation()}: \{error.code().label()}",
            )
            ignore(host.request_exit())
          }
      }
    }
  }
  ignore(host.destroy_window(window))
  required(host.stop())
  if runtime_error is Some(message) {
    abort(message)
  }
  println(
    "GPUI_X11_SMOKE exited window=\{win_id} frames=\{frames} pointer=\{saw_pointer} resize=\{saw_resize} post_resize_frame=\{saw_post_resize_frame} char_key=\{saw_char_key} escape=\{saw_escape}",
  )
  if verify_mode {
    if !saw_initial_frame ||
      !saw_pointer ||
      !saw_resize ||
      !saw_post_resize_frame ||
      !saw_char_key ||
      !saw_escape {
      abort(
        "verify mode incomplete: initial=\{saw_initial_frame} pointer=\{saw_pointer} resize=\{saw_resize} post_resize_frame=\{saw_post_resize_frame} char_key=\{saw_char_key} escape=\{saw_escape}",
      )
    }
  }
}
