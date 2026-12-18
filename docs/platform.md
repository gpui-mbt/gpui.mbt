# Platform boundary contract

Portable packages (`primitives/`, `core/`, `layout/`, `scene/`, `element/`, `app/`, `capability/`, `mcp/`) must remain free of OS handles and FFI (`scripts/lint_invariants.mbtx`). Native backends live in `platform/*`, `ubuntu/`, `x11/`, and `windows/`.

## macOS Metal scene extensions

`platform/macos.Host` accepts the scene feature levels below. These levels are
not a new public binary scene format: macOS transports the canonical schema-1
JSON, while Linux backends retain their own private flat records. The original
macOS dylib v1 function table and legacy preview path are unchanged. An older
dylib still handles legacy scenes; the optional extension symbols report
`unsupported_capability` when unavailable.

| Feature level | macOS native rendering |
| --- | --- |
| 4 | Solid rounded quads and borders rendered with an antialiased signed-distance function; rectangle clip chains and affine transforms apply. |
| 5 | Ordered image items with a host-owned frame uploaded as straight-alpha RGBA8. Images honor the item/image bounds, clip chains, transforms and opacity. |
| 6 | Bounded single-line `StyledTextRun` via CoreText (family, weight, size and origin), and opt-in readback of the presented Metal drawable. |

Upload image pixels with `Host::upload_image` before presenting the referenced
resource ID and frame index; the uploaded dimensions must match the resource
metadata. Host storage is limited to 64 MiB and 1,024 frames. Upload makes a
copy; `Host::release_image` releases an ID's frames and explicit renderer
recovery rebuilds GPU textures from the retained bytes. No file decoding or
remote resource loading is done by the backend.

`Host::present_and_capture` returns `(pixel_width, pixel_height, rgba)` where
RGBA8 rows run top-to-bottom. It captures the actual drawable contents, not
window chrome, no screen-capture permission or test hooks needed. It waits for
Metal completion and allocates a bounded buffer; use `Host::present` for normal
rendering. A visible/discoverable native drawable and Metal device are still
required.

Unsupported capabilities include gradients, arbitrary polygons, encoded image
decoding, multiline/bidi styled text, and color glyph rasterization. Font face
and weight matching use the installed macOS fonts with CoreText fallback;
results need not be pixel-identical to another backend. Existing unstyled text
keeps its original bounds and size limits. To run the background-window pixel
check against a production dylib on macOS: build with
`./script/build_and_run.sh --build`, then run
`_build/macos/GpuiNative.app/Contents/MacOS/GpuiNative --enhanced-scene`.
`./script/test_macos.sh` also includes this check.
