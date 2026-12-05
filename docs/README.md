# Documentation Index

All 64 design contracts, platform reports, conformance comparisons, and status
documents live under `docs/` at their canonical paths (referenced by
[scripts/check_contracts.py](../scripts/check_contracts.py) and
[upstream provenance](provenance.md)).

## 1. Core Contracts & Roadmap

- [product.md](product.md) — Product charter and core behavior contract
- [architecture.md](architecture.md) — Architecture, package boundaries, and dependency contract
- [platform.md](platform.md) — Platform boundary contract (M0)
- [provenance.md](provenance.md) — Upstream provenance and porting policy (M0)
- [compatibility.md](compatibility.md) — GPUI concept compatibility matrix (`upstream` pin ledger)
- [status.md](status.md) — Status, limits, and roadmap
- [codebase-gap-analysis.md](codebase-gap-analysis.md) — Codebase gap snapshot and foundation-first prioritization
- [testing.md](testing.md) — Testing, property-based testing, mutation, and quality contracts
- [performance.md](performance.md) — Performance measurement contract
- [release.md](release.md) — Production readiness and 1.0 release gates
- [production-readiness-gaps.md](production-readiness-gaps.md) — Current production-readiness gap register and remaining 1.0 blockers
- [security-boundaries.md](security-boundaries.md) — Explicit trust boundaries and executable boundary checks
- [api-stability.md](api-stability.md) — SemVer, deprecation, and public/backend API boundary policy

## 2. Layout, Elements, Painting, & Accessibility

- [flex-basis.md](flex-basis.md) — Explicit flex basis support
- [grid-container-query.md](grid-container-query.md) — Bounded grid layout and container queries
- [root-box-viewport.md](root-box-viewport.md) — Opt-in authored root boxes and physical viewports
- [element-layout-bounds.md](element-layout-bounds.md) — Retained input geometry refresh (`with_layout_bounds`)
- [element-opacity.md](element-opacity.md) — Element and node opacity support
- [element-scroll-viewports.md](element-scroll-viewports.md) — Bounded element scroll viewports
- [focus-scopes.md](focus-scopes.md) — Bounded live focus scopes (`FocusScopeSession`)
- [drag-session.md](drag-session.md) — Typed drag sessions (`DragSession[T]`)
- [anchored-deferred.md](anchored-deferred.md) — Bounded anchored attachments and deferred drawing
- [uniform-list.md](uniform-list.md) — Bounded genuine-core uniform lists (`UniformList`)
- [enhanced-paint.md](enhanced-paint.md) — Bounded enhanced paint (`Scene` -> `PaintCommand` -> `SceneItem`)
- [image-scene.md](image-scene.md) — Bounded image scene references
- [button-paint-palette.md](button-paint-palette.md) — Immutable `ButtonPaintPalette` for `controls/button`
- [accessibility.md](accessibility.md) — Shared headless accessibility tree foundation (`accessibility/`)

## 3. Text, IME, & Input Contracts

- [text-model.md](text-model.md) — Portable text value model (`text/`)
- [text-session.md](text-session.md) — Portable composition session contract (`text_session/`, GP-01A)
- [text-host-contract.md](text-host-contract.md) — Native text host contract (`text_host/`, GP-01B)
- [command-palette.md](command-palette.md) — Experimental reusable command palette composition contract
- [linux-text.md](linux-text.md) — Linux text measurement and Ubuntu grayscale drawing (`platform/linux_text/`)
- [linux-text-field.md](linux-text-field.md) — Experimental Linux single-line text field
- [ubuntu-ime.md](ubuntu-ime.md) — Experimental Ubuntu Wayland text sessions

## 4. Platform Backends & Runtime Integration

- [app-runtime.md](app-runtime.md) — Reusable native application runtime (`app/`)
- [native-ui-contract.md](native-ui-contract.md) — Shared native UI integration contract
- [shared-ui-host-contract.md](shared-ui-host-contract.md) — Shared UI host contract audit (GP-00)
- [macos-native.md](macos-native.md) — First macOS AppKit/Metal native slice
- [macos-background-host.md](macos-background-host.md) — Nonactivating macOS host (`Host::start_background`)
- [ubuntu.md](ubuntu.md) — Ubuntu Wayland/EGL/GLES2 native slice
- [ubuntu-desktop-acceptance.md](ubuntu-desktop-acceptance.md) — Ubuntu desktop VM smoke record and acceptance boundaries
- [windows-native.md](windows-native.md) — Windows Win32/D3D11 native slice
- [windows-button.md](windows-button.md) — Windows reusable Button fixture
- [windows-command-palette.md](windows-command-palette.md) — Windows command palette sample

## 5. Browser, Migration, & Capability / MCP

- [browser-demo.md](browser-demo.md) — Browser demos: Weekboard, interaction lab, and layout playground
- [electron-tauri-migration.md](electron-tauri-migration.md) — Electron and Tauri migration boundary
- [capability-lifecycle.md](capability-lifecycle.md) — Capability owner lifecycle (`Registry::new_owned`)
- [semantic-mutation.md](semantic-mutation.md) — Capability and MCP mutation contract
- [mcp-adapter.md](mcp-adapter.md) — MCP adapter and stdio fixture (`mcp/`)

## 6. Upstream Conformance Reports

- [conformance-accessory-policy.md](conformance-accessory-policy.md) — Existing macOS accessory policy (`LSUIElement`)
- [conformance-align-content.md](conformance-align-content.md) — Bounded wrapped-line content alignment (`AlignContent`)
- [conformance-axis-gaps.md](conformance-axis-gaps.md) — Independent physical flex gaps (`gap_x` / `gap_y`)
- [conformance-content-distribution.md](conformance-content-distribution.md) — Bounded distributed wrapped-line alignment
- [conformance-device-scale.md](conformance-device-scale.md) — Device-scale layout boundaries
- [conformance-flex-limits.md](conformance-flex-limits.md) — Flex min/max redistribution comparison
- [conformance-focus-traversal.md](conformance-focus-traversal.md) — Flat focus traversal and explicit input modality
- [conformance-fractional-grow.md](conformance-fractional-grow.md) — Fractional flex-grow comparison
- [conformance-fractional-shrink.md](conformance-fractional-shrink.md) — Fractional flex-shrink comparison
- [conformance-gap-budget.md](conformance-gap-budget.md) — Partial flex-grow gap budget
- [conformance-layout.md](conformance-layout.md) — Overflow alignment comparison
- [conformance-outside-pointer.md](conformance-outside-pointer.md) — Rendered outside-down capture (`PointerOutsideFrame`)
- [conformance-pointer.md](conformance-pointer.md) — Pointer boundary comparison
- [conformance-reverse-flow.md](conformance-reverse-flow.md) — Reverse main-axis flex flow
- [conformance-tab-groups.md](conformance-tab-groups.md) — Signed tab-group ordering

See also the [issue tracker index](../issues/README.md).
