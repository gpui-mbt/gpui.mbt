///|
const MAX_KEYMAP_ACTION_ID_UNITS : Int32 = 128

///|
const MAX_KEYMAP_CONTEXT_UNITS : Int32 = 128

///|
const MAX_KEYMAP_CHORD_STROKES : Int32 = 4

///|
const MAX_KEYMAP_BINDINGS : Int32 = 4096

///|
/// Logical key + modifier chord element for portable keymap matching.
#derive(Eq)
pub struct Keystroke {
  key : @primitives.Key
  modifiers : @primitives.Modifiers
}

///|
pub extend Keystroke with Eq::{not_equal, equal}

///|
pub fn Keystroke::new(
  key : @primitives.Key,
  modifiers : @primitives.Modifiers,
) -> Keystroke {
  { key, modifiers, }
}

///|
pub fn Keystroke::key(self : Keystroke) -> @primitives.Key {
  self.key
}

///|
pub fn Keystroke::modifiers(self : Keystroke) -> @primitives.Modifiers {
  self.modifiers
}

///|
/// Errors returned when validating a key binding registration.
#derive(Eq)
pub(all) enum KeymapError {
  EmptyActionId
  ActionIdTooLong
  EmptyContext
  ContextTooLong
  EmptyChord
  ChordTooLong
  BindingLimitExceeded
}

///|
pub extend KeymapError with Eq::{not_equal, equal}

///|
/// Registered action binding for one keystroke or bounded multi-stroke chord.
pub struct KeyBinding {
  context : String?
  priv strokes : Array[Keystroke]
  action_id : String
  priority : Int32
  allow_repeat : Bool
}

///|
pub fn KeyBinding::context(self : KeyBinding) -> String? {
  self.context
}

///|
pub fn KeyBinding::strokes(self : KeyBinding) -> Array[Keystroke] {
  copy_keystrokes(self.strokes)
}

///|
pub fn KeyBinding::action_id(self : KeyBinding) -> String {
  self.action_id
}

///|
pub fn KeyBinding::priority(self : KeyBinding) -> Int32 {
  self.priority
}

///|
pub fn KeyBinding::allow_repeat(self : KeyBinding) -> Bool {
  self.allow_repeat
}

///|
/// Result of matching a keystroke or chord prefix against a `Keymap`.
#derive(Eq)
pub(all) enum KeyMatch {
  Matched(String)
  Pending
  Unmatched
}

///|
pub extend KeyMatch with Eq::{not_equal, equal}

///|
/// Immutable, deterministic key-binding registry with context specificity,
/// priority, and last-registered-wins precedence.
pub struct Keymap {
  priv bindings : Array[KeyBinding]
}

///|
pub fn Keymap::new() -> Keymap {
  { bindings: [], }
}

///|
pub fn Keymap::bindings(self : Keymap) -> Array[KeyBinding] {
  let copied : Array[KeyBinding] = []
  for binding in self.bindings {
    copied.push({ ..binding, strokes: copy_keystrokes(binding.strokes), })
  }
  copied
}

///|
/// Register a single-stroke binding.
pub fn Keymap::bind(
  self : Keymap,
  stroke : Keystroke,
  action_id : String,
  context? : String,
  priority~ : Int32 = 0,
  allow_repeat~ : Bool = false,
) -> Result[Keymap, KeymapError] {
  self.bind_internal([stroke], action_id, context, priority, allow_repeat)
}

///|
/// Register a multi-stroke chord binding (1 to 4 keystrokes).
pub fn Keymap::bind_chord(
  self : Keymap,
  strokes : Array[Keystroke],
  action_id : String,
  context? : String,
  priority~ : Int32 = 0,
) -> Result[Keymap, KeymapError] {
  self.bind_internal(strokes, action_id, context, priority, false)
}

///|
fn Keymap::bind_internal(
  self : Keymap,
  strokes : Array[Keystroke],
  action_id : String,
  context : String?,
  priority : Int32,
  allow_repeat : Bool,
) -> Result[Keymap, KeymapError] {
  if self.bindings.length() >= MAX_KEYMAP_BINDINGS {
    return Err(BindingLimitExceeded)
  }
  if strokes.length() == 0 {
    return Err(EmptyChord)
  }
  if strokes.length() > MAX_KEYMAP_CHORD_STROKES {
    return Err(ChordTooLong)
  }
  if action_id.length() == 0 {
    return Err(EmptyActionId)
  }
  if action_id.length() > MAX_KEYMAP_ACTION_ID_UNITS {
    return Err(ActionIdTooLong)
  }
  match context {
    Some(value) =>
      if value.length() == 0 {
        return Err(EmptyContext)
      } else if value.length() > MAX_KEYMAP_CONTEXT_UNITS {
        return Err(ContextTooLong)
      }
    None => ()
  }
  let next = self.bindings()
  next.push({
    context,
    strokes: copy_keystrokes(strokes),
    action_id,
    priority,
    allow_repeat,
  })
  Ok({ bindings: next, })
}

///|
/// Resolve a single keystroke against active contexts (ordered outermost to
/// innermost). Higher context index wins; ties resolve by priority, then by
/// last-registered binding.
pub fn Keymap::resolve(
  self : Keymap,
  stroke : Keystroke,
  active_contexts : Array[String],
  repeat~ : Bool = false,
) -> KeyMatch {
  self.resolve_sequence([stroke], active_contexts, repeat)
}

///|
/// Match a portable `InputEvent`. Only `KeyPressed` triggers bindings.
pub fn Keymap::match_input(
  self : Keymap,
  event : @primitives.InputEvent,
  active_contexts : Array[String],
) -> KeyMatch {
  match event {
    @primitives.KeyPressed(key~, modifiers~, repeat~) =>
      self.resolve(Keystroke::new(key, modifiers), active_contexts, repeat~)
    _ => Unmatched
  }
}

///|
fn Keymap::resolve_sequence(
  self : Keymap,
  sequence : Array[Keystroke],
  active_contexts : Array[String],
  repeat : Bool,
) -> KeyMatch {
  if sequence.length() == 0 || sequence.length() > MAX_KEYMAP_CHORD_STROKES {
    return Unmatched
  }
  let context_ranks : Map[String, Int32] = Map([])
  for index = 0; index < active_contexts.length(); index = index + 1 {
    context_ranks.set(active_contexts[index], index)
  }
  let mut best_specificity = -2
  let mut best_priority = 0
  let mut best_order = -1
  let mut best_match : KeyMatch = Unmatched
  for order = 0; order < self.bindings.length(); order = order + 1 {
    let binding = self.bindings[order]
    if repeat && !binding.allow_repeat {
      continue
    }
    if binding.strokes.length() < sequence.length() {
      continue
    }
    let specificity = match binding.context {
      None => -1
      Some(ctx) =>
        match context_ranks.get(ctx) {
          Some(rank) => rank
          None => continue
        }
    }
    let mut prefix_matches = true
    for i = 0; i < sequence.length(); i = i + 1 {
      if binding.strokes[i] != sequence[i] {
        prefix_matches = false
        break
      }
    }
    if !prefix_matches {
      continue
    }
    let candidate = if binding.strokes.length() == sequence.length() {
      Matched(binding.action_id)
    } else {
      Pending
    }
    let wins = if specificity != best_specificity {
      specificity > best_specificity
    } else if binding.priority != best_priority {
      binding.priority > best_priority
    } else {
      order > best_order
    }
    if wins {
      best_specificity = specificity
      best_priority = binding.priority
      best_order = order
      best_match = candidate
    }
  }
  best_match
}

///|
/// Immutable state machine for multi-stroke chord matching.
pub struct KeyChordMatcher {
  priv pending : Array[Keystroke]
}

///|
pub fn KeyChordMatcher::new() -> KeyChordMatcher {
  { pending: [], }
}

///|
pub fn KeyChordMatcher::pending_strokes(
  self : KeyChordMatcher,
) -> Array[Keystroke] {
  copy_keystrokes(self.pending)
}

///|
pub fn KeyChordMatcher::clear(self : KeyChordMatcher) -> KeyChordMatcher {
  ignore(self)
  { pending: [], }
}

///|
/// Advance chord matching by one keystroke. `Escape` cancels a pending prefix
/// unless explicitly bound as a chord continuation; other non-matching keys
/// drop the pending prefix and retry as a fresh single keystroke.
pub fn KeyChordMatcher::step(
  self : KeyChordMatcher,
  keymap : Keymap,
  stroke : Keystroke,
  active_contexts : Array[String],
  repeat~ : Bool = false,
) -> (KeyChordMatcher, KeyMatch) {
  if self.pending.length() > 0 {
    let combined = copy_keystrokes(self.pending)
    combined.push(stroke)
    match keymap.resolve_sequence(combined, active_contexts, repeat) {
      Matched(action_id) => (KeyChordMatcher::new(), Matched(action_id))
      Pending => ({ pending: combined, }, Pending)
      Unmatched =>
        if stroke.key is @primitives.Escape {
          (KeyChordMatcher::new(), Unmatched)
        } else {
          KeyChordMatcher::new().step(keymap, stroke, active_contexts, repeat~)
        }
    }
  } else {
    match keymap.resolve_sequence([stroke], active_contexts, repeat) {
      Matched(action_id) => (KeyChordMatcher::new(), Matched(action_id))
      Pending => ({ pending: [stroke], }, Pending)
      Unmatched => (KeyChordMatcher::new(), Unmatched)
    }
  }
}

///|
/// Route a keyboard/input event through the focused element subtree and resolve
/// the matching keymap action along its root-to-focused context chain.
pub fn ElementTree::dispatch_key_action(
  self : ElementTree,
  keymap : Keymap,
  event : @primitives.InputEvent,
  contexts : Map[UInt64, String],
) -> (DispatchPlan, KeyMatch) {
  let plan = self.dispatch_input(event)
  match (event, plan.target()) {
    (@primitives.KeyPressed(..), Some(_)) => {
      let active_contexts : Array[String] = []
      for id in plan.capture() {
        match contexts.get(id) {
          Some(context) => active_contexts.push(context)
          None => ()
        }
      }
      (plan, keymap.match_input(event, active_contexts))
    }
    _ => (plan, Unmatched)
  }
}

///|
fn copy_keystrokes(strokes : Array[Keystroke]) -> Array[Keystroke] {
  let copied : Array[Keystroke] = []
  for stroke in strokes {
    copied.push(stroke)
  }
  copied
}
