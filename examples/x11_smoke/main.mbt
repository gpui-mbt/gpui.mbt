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
  let accent = match @primitives.Color::rgba(64, 160, 240, 255) {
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
fn log_input(input : @primitives.InputEvent) -> Unit {
  match input {
    @primitives.PointerButtonPressed(position~, button=@primitives.Primary, ..) =>
      println(
        "GPUI_X11_SMOKE pointer_press x=\{position.x()} y=\{position.y()}",
      )
    @primitives.KeyPressed(key=@primitives.Escape, ..) =>
      println("GPUI_X11_SMOKE key escape")
    @primitives.KeyPressed(key=@primitives.Character(value), ..) =>
      println("GPUI_X11_SMOKE key character=\{value}")
    _ => ()
  }
}

///|
fn main {
  let host = required(@native.Host::start())
  required(host.require_capability(@platform.NativeWindow))
  required(host.require_capability(@platform.QuadFrames))
  required(host.require_capability(@platform.PointerKeyboard))
  let window = required(
    host.create_window(480, 280, "gpui.mbt X11 native smoke"),
  )
  let mut width = 480
  let mut height = 280
  let mut scale = 1.0
  let mut dirty = true
  let mut frames = 0
  let mut runtime_error : String? = None
  println("GPUI_X11_SMOKE started width=480 height=280")
  while host.state() == @native.Running && runtime_error is None {
    match host.dispatch(100) {
      Err(error) => {
        runtime_error = Some("\{error.operation()}: \{error.code().label()}")
        ignore(host.request_exit())
      }
      Ok(events) =>
        for event in events {
          scale = event.scale()
          match event.kind() {
            @platform.Resized(width=w, height=h) => {
              width = w.to_int()
              height = h.to_int()
              dirty = true
              println("GPUI_X11_SMOKE resized width=\{w} height=\{h}")
            }
            @platform.ScaleChanged => dirty = true
            @platform.FrameCompleted => {
              frames += 1
              println("GPUI_X11_SMOKE frame completed=\{frames}")
            }
            @platform.CloseRequested => {
              println("GPUI_X11_SMOKE close_requested")
              ignore(host.request_exit())
            }
            @platform.Input(input) => {
              log_input(input)
              if input is @primitives.KeyPressed(key=@primitives.Escape, ..) {
                ignore(host.request_exit())
              }
            }
            _ => ()
          }
        }
    }
    if dirty && host.state() == @native.Running {
      match host.present(window, quad_scene(width, height, scale)) {
        Ok(_) => dirty = false
        Err(error) =>
          if error.code() is @diagnostics.Busy {
            ()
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
  println("GPUI_X11_SMOKE exited frames=\{frames}")
  if frames == 0 {
    abort("no frame completed")
  }
}
