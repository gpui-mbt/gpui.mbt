# Ubuntu native X11 visible-window verification

Date: 2026-12-15
Fixed source commit: `bd7ff4e65072d66e22c5f26eddf6af51d2db19bb` (`main` at verification time)

## Selected previously unverified item

The selected item was a current-main, visible Ubuntu native window lifecycle using the `x11/` backend: launch, real rendering, resize, pointer input, keyboard input, and process exit.

This was selected because the README quick verification is unit/headless-oriented, while the existing native-input records are for an older source commit and explicitly scope their evidence to owned Xvfb / Weston / software-rendered environments. Those records are useful regression evidence, but they are not a current-main direct visible X11 window PASS.

## Environment

| Item | Observed value |
| --- | --- |
| OS | Ubuntu 22.04.5 LTS, x86_64 |
| Kernel | `6.8.0-1060-aws` |
| CPU | `Intel(R) Xeon(R) Processor`, 8 CPUs |
| MoonBit | `moon 0.1.20261126`; `moonc v1.0.0-rc1+3c0520448`; `moonrun 0.1.20261126` |
| Display | Real X11 display `:0`, X.Org version 11.0 |
| Xvfb | Not used for the X11 smoke result |
| Weston / Wayland compositor | Not used for the X11 smoke result |
| GPU device | No `/dev/dri` device was present |
| OpenGL renderer | Mesa `llvmpipe (LLVM 15.0.7, 256 bits)` |
| Hardware acceleration | `Accelerated: no`; software rendering |

This PASS is therefore limited to the software-rendered direct X11 path. Input was exercised through desktop-session input events, not physical keyboard or mouse hardware. The result is not evidence for direct Wayland on a physical Ubuntu session and not evidence for hardware GPU rendering.

## Reproduction steps

```sh
git clone https://github.com/gpui-mbt/gpui.mbt.git
cd gpui.mbt
# Check out a revision that contains examples/x11_smoke, such as the
# revision containing this verification document. The SHA above records
# the upstream base; that base alone does not contain the smoke example.

# Use the repository-workflow-pinned MoonBit toolchain:
# moon 0.1.20261126 / moonc v1.0.0-rc1+3c0520448.
# Install the native development libraries used by the workflow, including
# X11, EGL, GLESv2, xkbcommon, and a C toolchain.

moon build examples/x11_smoke --target native
DISPLAY=:0 GPUI_NATIVE_E2E=1 \
  ./_build/native/debug/build/examples/x11_smoke/x11_smoke.exe \
  >x11-smoke.log 2>&1
```

While the window is visible, click inside it, resize it, type a character, and press Escape. The smoke executable exits after Escape and fails with `no frame completed` if no frame completion event was observed.

## Result

| Check | Result | Evidence |
| --- | --- | --- |
| Native window launch | PASS | `GPUI_X11_WINDOW ... "width":480,"height":280` in `x11-smoke.log` |
| Visible rendering / frame completion | PASS | Six `GPUI_X11_FRAME` / `frame completed` log records and the screenshots below |
| Resize handling | PASS | `GPUI_X11_SMOKE resized width=640 height=360` followed by frames at 640x360 |
| Pointer click input | PASS | `GPUI_X11_SMOKE pointer_press x=60 y=62` |
| Keyboard input | PASS | `GPUI_X11_SMOKE key character=x` and `GPUI_X11_SMOKE key escape` |
| Clean exit after Escape | PASS | `GPUI_X11_SMOKE exited frames=6` |
| Hardware GPU rendering | BLOCKED by environment | No `/dev/dri`; renderer was llvmpipe software rendering |
| Direct Wayland physical-session rendering | BLOCKED by environment | Verification display was X11; no physical Wayland session was available |

## Validation of the verification patch

The following repository checks passed after adding the smoke executable and contract entry:

| Command | Result |
| --- | --- |
| `moon fmt --check` | PASS |
| `moon check --target js --deny-warn` | PASS |
| `moon test` | PASS: 1293 passed, 0 failed |
| `moon run scripts/lint_invariants.mbtx` | PASS |
| `python3 scripts/check_contracts.py` | PASS |
| `moon build examples/x11_smoke --target native` | PASS |

## Evidence files

- [x11-smoke.log](x11-smoke.log)
- [x11-initial.png](x11-initial.png)
- [x11-after-click.png](x11-after-click.png)
- [x11-after-resize.png](x11-after-resize.png)

### Initial visible window

![Initial visible X11 window](x11-initial.png)

### After pointer click

![Visible X11 window after pointer click](x11-after-click.png)

### After resize to 640x360

![Visible X11 window after resize](x11-after-resize.png)
