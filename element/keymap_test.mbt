///|
fn keymap_test_stroke(
  key : @primitives.Key,
  control~ : Bool = false,
  shift~ : Bool = false,
  alt~ : Bool = false,
  meta~ : Bool = false,
) -> @element.Keystroke {
  @element.Keystroke::new(
    key,
    @primitives.Modifiers::new(shift~, control~, alt~, meta~),
  )
}

///|
test "keymap resolves context specificity, priority, last-wins override, and repeats" {
  let ctrl_s = keymap_test_stroke(@primitives.Character("s"), control=true)
  let base = @element.Keymap::new()
    .bind(ctrl_s, "global.save")
    .unwrap()
    .bind(ctrl_s, "workspace.save", context="workspace", priority=10)
    .unwrap()
    .bind(ctrl_s, "editor.save", context="editor", priority=1)
    .unwrap()
    .bind(ctrl_s, "editor.save.override", context="editor", priority=1)
    .unwrap()

  // Global only
  assert_true(base.resolve(ctrl_s, []) == @element.Matched("global.save"))
  // Outer context only
  assert_true(
    base.resolve(ctrl_s, ["workspace"]) == @element.Matched("workspace.save"),
  )
  // Innermost context ("editor" at index 1) beats higher priority in outer ("workspace" at index 0),
  // and last-registered wins among equal specificity & priority.
  assert_true(
    base.resolve(ctrl_s, ["workspace", "editor"]) ==
    @element.Matched("editor.save.override"),
  )
  // Repeat suppressed unless allow_repeat is true.
  assert_true(
    base.resolve(ctrl_s, ["editor"], repeat=true) == @element.Unmatched,
  )
  let with_repeat = base
    .bind(
      keymap_test_stroke(@primitives.ArrowDown),
      "list.down",
      allow_repeat=true,
    )
    .unwrap()
  assert_true(
    with_repeat.resolve(
      keymap_test_stroke(@primitives.ArrowDown),
      [],
      repeat=true,
    ) ==
    @element.Matched("list.down"),
  )
}

///|
test "chord matcher completes, cancels on Escape, and retries unmatched suffix" {
  let ctrl_k = keymap_test_stroke(@primitives.Character("k"), control=true)
  let ctrl_s = keymap_test_stroke(@primitives.Character("s"), control=true)
  let save = keymap_test_stroke(@primitives.Character("w"), control=true)
  let esc = keymap_test_stroke(@primitives.Escape)
  let keymap = @element.Keymap::new()
    .bind_chord([ctrl_k, ctrl_s], "chord.save", context="editor")
    .unwrap()
    .bind(save, "single.close", context="editor")
    .unwrap()

  let matcher = @element.KeyChordMatcher::new()
  let (pending, m1) = matcher.step(keymap, ctrl_k, ["editor"])
  assert_true(m1 == @element.Pending)
  assert_true(pending.pending_strokes() == [ctrl_k])

  let (done, m2) = pending.step(keymap, ctrl_s, ["editor"])
  assert_true(m2 == @element.Matched("chord.save"))
  assert_true(done.pending_strokes() == [])

  // Escape cancels pending chord cleanly, and explicit clear drops pending strokes.
  let (pending2, _) = matcher.step(keymap, ctrl_k, ["editor"])
  assert_true(pending2.clear().pending_strokes() == [])
  let (cancelled, m3) = pending2.step(keymap, esc, ["editor"])
  assert_true(m3 == @element.Unmatched)
  assert_true(cancelled.pending_strokes() == [])

  // Unmatched continuation drops prefix and retries stroke as single stroke.
  let (pending3, _) = matcher.step(keymap, ctrl_k, ["editor"])
  let (retried, m4) = pending3.step(keymap, save, ["editor"])
  assert_true(m4 == @element.Matched("single.close"))
  assert_true(retried.pending_strokes() == [])
}

///|
test "ElementTree::dispatch_key_action routes focused capture contexts only" {
  let rect = @primitives.Rect::new(0.0, 0.0, 100.0, 100.0).unwrap()
  let tree = @element.ElementTree::new([
      @element.ElementNode::new(1UL, None, rect).with_focusable(true),
      @element.ElementNode::new(2UL, Some(1UL), rect).with_focusable(true),
    ])
    .unwrap()
    .with_focus(2UL)
    .unwrap()
  let enter = keymap_test_stroke(@primitives.Enter)
  let keymap = @element.Keymap::new()
    .bind(enter, "root.submit", context="Workspace")
    .unwrap()
    .bind(enter, "leaf.submit", context="Palette")
    .unwrap()
  let contexts : Map[UInt64, String] = Map([
    (1UL, "Workspace"),
    (2UL, "Palette"),
  ])
  let press = @primitives.KeyPressed(
    key=@primitives.Enter,
    modifiers=@primitives.Modifiers::none(),
    repeat=false,
  )
  let (plan, result) = tree.dispatch_key_action(keymap, press, contexts)
  assert_true(plan.target() == Some(2UL))
  assert_true(result == @element.Matched("leaf.submit"))

  // Unfocused tree yields Unmatched even for bound global keys.
  let (unfocused_plan, unfocused_result) = tree
    .clear_focus()
    .dispatch_key_action(
      @element.Keymap::new().bind(enter, "global.submit").unwrap(),
      press,
      contexts,
    )
  assert_true(unfocused_plan.target() is None)
  assert_true(unfocused_result == @element.Unmatched)
}

///|
test "keymap validates empty and oversized arguments" {
  let k = keymap_test_stroke(@primitives.Space)
  let empty_map = @element.Keymap::new()
  assert_true(empty_map.bind(k, "") is Err(@element.EmptyActionId))
  let long_action = String::make(129, 'a')
  assert_true(empty_map.bind(k, long_action) is Err(@element.ActionIdTooLong))
  assert_true(empty_map.bind(k, "ok", context="") is Err(@element.EmptyContext))
  assert_true(
    empty_map.bind(k, "ok", context=String::make(129, 'c'))
    is Err(@element.ContextTooLong),
  )
  assert_true(empty_map.bind_chord([], "ok") is Err(@element.EmptyChord))
  assert_true(
    empty_map.bind_chord([k, k, k, k, k], "ok") is Err(@element.ChordTooLong),
  )
}

///|
fn keymap_pbt_mod(value : Int32, limit : Int32) -> Int32 {
  let rem = value % limit
  if rem < 0 {
    rem + limit
  } else {
    rem
  }
}

///|
fn keymap_pbt_stroke(tag : Int32) -> @element.Keystroke {
  match keymap_pbt_mod(tag, 4) {
    0 => keymap_test_stroke(@primitives.Character("a"), control=true)
    1 => keymap_test_stroke(@primitives.Character("b"), alt=true)
    2 => keymap_test_stroke(@primitives.Enter)
    _ => keymap_test_stroke(@primitives.Space, shift=true)
  }
}

///|
fn keymap_pbt_context(tag : Int32) -> String? {
  match keymap_pbt_mod(tag, 4) {
    0 => None
    1 => Some("root")
    2 => Some("panel")
    _ => Some("field")
  }
}

///|
fn keymap_pbt_reference_resolve(
  specs : Array[(Int32, Int32, Int32, Bool)],
  query : @element.Keystroke,
  active : Array[String],
  repeat : Bool,
) -> @element.KeyMatch {
  let mut best_spec = -2
  let mut best_prio = 0
  let mut best_order = -1
  let mut best_action : String? = None
  for order = 0; order < specs.length(); order = order + 1 {
    let (s_tag, c_tag, prio, allow_rep) = specs[order]
    if repeat && !allow_rep {
      continue
    }
    if keymap_pbt_stroke(s_tag) != query {
      continue
    }
    let spec = match keymap_pbt_context(c_tag) {
      None => -1
      Some(ctx) => {
        let mut found = -2
        for i = 0; i < active.length(); i = i + 1 {
          if active[i] == ctx {
            found = i
          }
        }
        if found < 0 {
          continue
        }
        found
      }
    }
    let wins = if spec != best_spec {
      spec > best_spec
    } else if prio != best_prio {
      prio > best_prio
    } else {
      order > best_order
    }
    if wins {
      best_spec = spec
      best_prio = prio
      best_order = order
      best_action = Some("act-\{order}")
    }
  }
  match best_action {
    Some(id) => @element.Matched(id)
    None => @element.Unmatched
  }
}

///|
// Stable suite ID: element.keymap.precedence-v1
// SHA-256("gpui.mbt:pbt:v1:47505549:element.keymap.precedence-v1")[:8] = 0xc7d619068d62e4e4
test "property keymap precedence matches independent reference resolver" {
  @quickcheck.check(
    (input : (Array[(Int32, Int32, Int32, Bool)], Int32, Int32, Bool)) => {
      let (raw_specs, query_tag, chain_tag, repeat) = input
      let specs : Array[(Int32, Int32, Int32, Bool)] = []
      let mut keymap = @element.Keymap::new()
      for i = 0; i < raw_specs.length(); i = i + 1 {
        let (s_tag, c_tag, raw_prio, allow_rep) = raw_specs[i]
        let prio = keymap_pbt_mod(raw_prio, 5) - 2
        specs.push((s_tag, c_tag, prio, allow_rep))
        let stroke = keymap_pbt_stroke(s_tag)
        let action = "act-\{i}"
        keymap = match keymap_pbt_context(c_tag) {
          None =>
            keymap
            .bind(stroke, action, priority=prio, allow_repeat=allow_rep)
            .unwrap()
          Some(ctx) =>
            keymap
            .bind(
              stroke,
              action,
              context=ctx,
              priority=prio,
              allow_repeat=allow_rep,
            )
            .unwrap()
        }
      }
      let active : Array[String] = match keymap_pbt_mod(chain_tag, 4) {
        0 => []
        1 => ["root"]
        2 => ["root", "panel"]
        _ => ["root", "panel", "field"]
      }
      let query = keymap_pbt_stroke(query_tag)
      keymap.resolve(query, active, repeat~) ==
      keymap_pbt_reference_resolve(specs, query, active, repeat)
    },
    count=256,
    max_size=32,
    max_shrinks=500,
    seed=14399724374496306404,
  )
}
