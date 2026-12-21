# Security and Trust Boundaries

`gpui.mbt` is a GUI framework, not an OS sandbox, yet every boundary that
accepts untrusted host events, application text/geometry, decoded assets, or
external automation input must enforce explicit bounds and fail with structured
errors rather than trapping, panicking, or corrupting state.

All six boundary classes below are exercised by the portable regression suite in
[testing/security_boundaries/security_test.mbt](../testing/security_boundaries/security_test.mbt).

## 1. Unsafe and FFI Ownership

- **Native surface boundaries**: OS handles (`NSWindow`, Wayland surfaces,
  X11 windows, HWND/D3D11 contexts, CoreText/Pango/DirectWrite fonts) stay inside
  platform adapter packages (`platform/macos*`, `platform/linux_text`,
  `platform/windows*`, `ubuntu/`, `windows/`, `x11/`).
- **Portable core isolation**: Core MoonBit packages never expose raw pointers
  or OS handles; [contracts enforcement](../scripts/check_contracts.py) and
  [invariant linting](../scripts/lint_invariants.mbtx) reject forbidden runtime
  edges and FFI usage in portable packages.
- **Resource teardown**: Entity handles, [TextSession](../text_session/model.mbt)
  tokens, and [AccessibilityModel](../accessibility/accessibility.mbt) revisions check live
  owner/generation state before use and reject stale or destroyed handles.

## 2. Untrusted Text, Images, and Scene Dimensions

- **UTF-8 / UTF-16 safety**: [TextDocument](../text/document.mbt) rejects
  malformed surrogates (`MalformedUtf16`), negative offsets (`NegativeOffset`),
  reversed ranges (`ReversedRange`), mid-surrogate splits (`SplitSurrogate`),
  mid-codepoint UTF-8 offsets (`SplitUtf8`), and out-of-bounds slices (`OutOfBounds`).
- **Bounded input controls**: [TextField](../controls/text_field/model.mbt)
  caps text payload size (`4096` UTF-8 bytes), font metrics (`MAX_FIELD_FONT_SIZE`),
  and geometry extents, while rejecting mismatched measurements or admission failures.
- **Images and scenes**: [ImageData](../scene/image.mbt) requires valid 64-char
  lowercase hex SHA-256 content identities, dimensions in `1..16384`, frame count
  in `1..256`, and total pixel product `<= 16,777,216`; [SceneSnapshot](../scene/snapshot.mbt)
  rejects unknown/duplicate clip chains, opacity outside `[0.0, 1.0]`, and excessive
  item counts or text lengths.
- **Accessibility**: Node count, tree depth, label length, and action count per
  node are bounded and return typed errors (`AccessibilityError`).

## 3. Malformed Clipboard, Input, and External Automation Data

- **JSON-RPC / MCP wire validation**: [mcp/protocol.mbt](../mcp/protocol.mbt)
  enforces request byte caps, rejects malformed JSON (`-32700`), duplicate keys
  (`validate_unique_json_keys`), missing/unknown protocol metadata (`-32602` / `-32022`),
  and unknown tools/methods without panicking.
- **Ingress caps**: [EventIngress](../platform/events.mbt) bounds queued event
  depth, validates backing scales, and rejects sequence exhaustion or ingress after
  window close.

## 4. Host File, Environment, and Service Access

- **Default-deny host services**: [migration/host_services](../migration/host_services/pkg.generated.mbti)
  denies clipboard, file read/write/dialog, notification, shell URL, storage, and
  process-environment requests unless the matching `ServiceCapability` was
  explicitly advertised as `Available`, and rejects completions referencing
  destroyed `ScopeId`s.

## 5. Integer Overflow, Non-Finite Values, and Geometry Limits

- **NaN / Inf / Overflow**: Geometry primitives (`Point`, `Size`, `Rect`), colors
  (`Color`, `FloatColor`), [AffineTransform](../scene/snapshot.mbt), `ScrollState`,
  `DragGesture`, and `Layout` reject `NaN`, `+/-Inf`, negative extents, channel values
  outside valid ranges, and bounding-box coordinate overflows.
- **Recursion depth caps**: `MAX_FLEX_TREE_DEPTH` (`64`) and `MAX_ELEMENT_DEPTH`
  (`64`) reject overly deep trees deterministically before stack exhaustion.

## 6. Callback Lifetime and Reentrancy

- **Core context & task tokens**: [core/app.mbt](../core/app.mbt) and
  [core/entity.mbt](../core/entity.mbt) enforce phase transitions so re-entrant
  reads, writes, destroys, or drains inside `update`/`dispatch` callbacks fail with
  typed errors (`ReentrantUpdate`), and leaked `Context` / `TaskContext` values
  fail outside their owning invocation.
- **Lifetime-bound capability registries**: `Registry::new_owned(app)` immediately
  revokes capability bindings when the owning `App` requests stop.
- **Input/session epochs**: `TextSession` invalidates `SessionTarget` tokens on
  every state transition, preventing replay attacks or stale batch commits.
