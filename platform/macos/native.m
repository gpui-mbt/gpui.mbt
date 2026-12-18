#import <AppKit/AppKit.h>
#import <QuartzCore/CAMetalLayer.h>
#import <Metal/Metal.h>
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stddef.h>
#include "abi.h"
#include "../macos_text/macos_text.h"

@interface GPWindow : NSObject <NSWindowDelegate>
@property NSWindow *window;
@property CAMetalLayer *surface;
@property int64_t token, sequence;
@property double scale;
@property BOOL closing;
@property BOOL ime_enabled;
@property NSRect ime_caret;
@property BOOL text_armed;
@property int64_t text_epoch, text_sequence, text_armed_sequence;
@end
@interface GPView : NSView <NSTextInputClient>
@property(weak) GPWindow *owner;
@property BOOL marked;
@property NSRange marked_range;
@property NSRange marked_selection;
@property(strong) NSString *marked_text;
@property NSUInteger last_modifiers;
@property unsigned short last_key_code;
@property BOOL last_is_repeat;
@property BOOL ime_in_keydown;
@property int ime_keydown_outcome; // 0 none, 1 committed, 2 cancelled
- (void)resetImeState;
@end
static NSMutableDictionary<NSNumber *, GPWindow *> *windows;
static NSMutableArray<NSDictionary *> *events;
static NSMutableArray<NSDictionary *> *text_events;
static NSDictionary *current;
static id<MTLDevice> device;
static id<MTLCommandQueue> queue;
static id<MTLRenderPipelineState> pipeline;
static id<MTLTexture> white_mask_texture;

@interface GPImageFrame : NSObject
@property NSData *pixels;
@property NSUInteger width, height;
@property id<MTLTexture> texture;
@end
@implementation GPImageFrame
@end

static NSMutableDictionary<NSNumber *, NSMutableDictionary<NSNumber *, GPImageFrame *> *> *image_frames;
static NSUInteger image_bytes, image_count;
static NSData *captured_bgra;
static NSUInteger captured_width, captured_height, captured_stride;
static int64_t captured_window;
static const NSUInteger max_frame_bytes = 64 * 1024 * 1024;

static void clear_capture(void) {
  captured_bgra = nil;
  captured_window = 0;
  captured_width = captured_height = captured_stride = 0;
}
static int64_t next_token, result_token, host_epoch, next_text_epoch;
static NSData *text_result;
static int state; // 0 uninitialized/stopped, 1 running, 2 quiescing
static BOOL overflow, text_overflow, background_host;
#ifdef GPUI_TESTING
/* -1 uses the real AppKit key state; 0/1 force it for deterministic E2E only. */
static NSData *frame_pixels;
static NSUInteger frame_width, frame_height, frame_stride;
static int64_t frame_window_token;
static double frame_scale;
static double test_scale_override;
static NSPasteboard *test_clipboard;
#endif
static void append_event(GPWindow *w, int kind, double x, double y, int mods,
                         int code, int repeat, double width, double height) {
  if (w.closing && kind != 13) return;
  if (events.count >= 4096) { overflow = YES; return; }
  int64_t sequence = w ? ++w.sequence : 0;
  [events addObject:@{@"kind":@(kind), @"token":@(w ? w.token : 0), @"seq":@(sequence),
    @"scale":@(w ? w.scale : 1), @"x":@(x), @"y":@(y), @"mods":@(mods), @"code":@(code), @"repeat":@(repeat),
    @"width":@(width), @"height":@(height)}];
}
static void emit(GPWindow *w, int kind, double x, double y, int mods, int code, int repeat) {
  append_event(w, kind, x, y, mods, code, repeat,
      w ? w.window.contentView.bounds.size.width : 0,
      w ? w.window.contentView.bounds.size.height : 0);
}
static void emit_scroll(GPWindow *w, double x, double y, double delta_x,
                        double delta_y, int mods) {
  append_event(w, 16, x, y, mods, 0, 0, delta_x, delta_y);
}
/* Composition frames are bounded at the host boundary. AppKit ranges and
 * MoonBit strings are UTF-16; the MoonBit decoder repeats the validation. */
static void emit_composition(GPWindow *w, int code, NSString *text,
                             NSUInteger cursor) {
  if (!w || w.closing) return;
  if (!text) text = @"";
  NSUInteger limit = code == 2 ? 65536 : 16384;
  if (text.length > limit) {
    NSRange tail = [text rangeOfComposedCharacterSequenceAtIndex:limit - 1];
    text = [text substringToIndex:tail.location];
  }
  if (cursor == NSNotFound || cursor > text.length) cursor = text.length;
  NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data];
  /* An armed text-input session owns composition delivery. A start frame needs
   * no portable record because the session epoch already identifies it. */
  if (w.text_armed) {
    if (code == 0) return;
    if (text_events.count >= 4096) { text_overflow = YES; return; }
    if (events.count >= 4096) { overflow = YES; text_overflow = YES; return; }
    int64_t sequence = ++w.text_sequence;
    int64_t win_seq = ++w.sequence;
    [text_events addObject:@{@"kind":@(code), @"token":@(w.token),
      @"seq":@(sequence), @"epoch":@(w.text_epoch), @"win_seq":@(win_seq),
      @"cursor":@((double)cursor), @"text":data}];
    /* Mirror the record on the ordinary event queue as kind 20 so an
     * application that pumps platform events parks it instead of losing it.
     * The mirror shares win_seq with the text queue for causal fencing and
     * carries the text epoch in x/epoch and the portable sequence in height,
     * so stale mirrors are dropped cleanly on close/cancel/reopen. */
    [events addObject:@{@"kind":@(20), @"token":@(w.token),
      @"seq":@(win_seq), @"scale":@(w.scale), @"x":@((double)w.text_epoch), @"y":@(0.0),
      @"mods":@(0), @"code":@(code), @"repeat":@(0),
      @"width":@((double)cursor), @"height":@((double)sequence), @"epoch":@(w.text_epoch), @"text":data}];
    return;
  }
  if (events.count >= 4096) { overflow = YES; return; }
  int64_t sequence = ++w.sequence;
  [events addObject:@{@"kind":@(17), @"token":@(w.token), @"seq":@(sequence),
    @"scale":@(w.scale), @"x":@(0.0), @"y":@(0.0), @"mods":@(0),
    @"code":@(code), @"repeat":@(0), @"width":@((double)cursor),
    @"height":@(0.0), @"text":data}];
}
static void emit_key(GPWindow *w, int kind, int mods, int code, int repeat,
                     NSString *text) {
  NSUInteger before = events.count;
  emit(w, kind, 0, 0, mods, code, repeat);
  if (events.count > before) {
    NSMutableDictionary *event = [events.lastObject mutableCopy];
    event[@"text"] = [text dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data];
    events[events.count-1] = event;
  }
}
static void resize_surface(GPWindow *w) {
  double scale = w.window.backingScaleFactor;
#ifdef GPUI_TESTING
  if (test_scale_override > 0) scale = test_scale_override;
#endif
  BOOL changed = scale != w.scale;
  w.scale = scale;
  w.surface.contentsScale = scale;
  NSSize size = w.window.contentView.bounds.size;
  w.surface.drawableSize = CGSizeMake(MAX(1, ceil(size.width * scale)), MAX(1, ceil(size.height * scale)));
  if (changed) emit(w, 4, 0, 0, 0, 0, 0);
}
@implementation GPWindow
- (BOOL)windowShouldClose:(NSWindow *)sender { (void)sender; emit(self, 12, 0, 0, 0, 0, 0); return NO; }
- (void)windowDidResize:(NSNotification *)note { (void)note; resize_surface(self); emit(self, 2, 0, 0, 0, 0, 0); }
- (void)windowDidMove:(NSNotification *)note { (void)note; resize_surface(self); emit(self, 3, self.window.frame.origin.x, self.window.frame.origin.y, 0, 0, 0); }
- (void)windowDidChangeBackingProperties:(NSNotification *)note { (void)note; resize_surface(self); }
- (void)windowDidBecomeKey:(NSNotification *)note { (void)note; emit(self, 5, 0, 0, 0, 0, 0); }
- (void)windowDidResignKey:(NSNotification *)note {
  (void)note;
  [(GPView *)self.window.contentView unmarkText];
  if (self.text_armed && text_events.count < 4096) {
    [text_events addObject:@{@"kind":@(5), @"token":@(self.token),
      @"seq":@(++self.text_sequence), @"epoch":@(self.text_epoch),
      @"win_seq":@(self.sequence),
      @"cursor":@(0.0), @"text":[NSData data]}];
  }
  emit(self, 6, 0, 0, 0, 0, 0);
}
@end
static int modifier_bits(NSUInteger f) {
  return ((f & NSEventModifierFlagShift) ? 1 : 0) | ((f & NSEventModifierFlagControl) ? 2 : 0) |
    ((f & NSEventModifierFlagOption) ? 4 : 0) | ((f & NSEventModifierFlagCommand) ? 8 : 0);
}
static int modifiers(NSEvent *event) {
  return modifier_bits(event.modifierFlags);
}
@implementation GPView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { (void)event; return YES; }
- (void)updateTrackingAreas {
  for (NSTrackingArea *area in self.trackingAreas) [self removeTrackingArea:area];
  [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseMoved | NSTrackingActiveAlways | NSTrackingInVisibleRect owner:self userInfo:nil]];
  [super updateTrackingAreas];
}
- (void)pointer:(NSEvent *)event kind:(int)kind {
  GPWindow *owner = self.owner;
  if (!owner || owner.closing) return;
  resize_surface(owner);
  NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
  // A repeated mouse-down is published as its own kind; the repeat slot carries
  // the AppKit click count (0 for ordinary presses, at least 2 here).
  NSInteger clicks = (NSInteger)event.clickCount;
  int out_kind = (kind == 8 && clicks >= 2) ? 18 : kind;
  NSUInteger before = events.count;
  emit(owner, out_kind, p.x, p.y, modifiers(event), (int)event.buttonNumber,
       (int)(out_kind == 18 ? clicks : 0));
  if (out_kind == 7 && event.type != NSEventTypeMouseMoved &&
      events.count > before) {
    NSMutableDictionary *mutable = [events.lastObject mutableCopy];
    mutable[@"drag"] = @(1);
    events[events.count - 1] = mutable;
  }
}
- (void)mouseMoved:(NSEvent *)e { [self pointer:e kind:7]; }
- (void)mouseDragged:(NSEvent *)e { [self pointer:e kind:7]; }
- (void)rightMouseDragged:(NSEvent *)e { [self pointer:e kind:7]; }
- (void)otherMouseDragged:(NSEvent *)e { [self pointer:e kind:7]; }
- (void)mouseDown:(NSEvent *)e { [self pointer:e kind:8]; }
- (void)rightMouseDown:(NSEvent *)e { [self pointer:e kind:8]; }
- (void)otherMouseDown:(NSEvent *)e { [self pointer:e kind:8]; }
- (void)mouseUp:(NSEvent *)e { [self pointer:e kind:9]; }
- (void)rightMouseUp:(NSEvent *)e { [self pointer:e kind:9]; }
- (void)otherMouseUp:(NSEvent *)e { [self pointer:e kind:9]; }
- (void)scrollWheel:(NSEvent *)e {
  GPWindow *owner = self.owner;
  if (!owner || owner.closing) return;
  resize_surface(owner);
  NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
  emit_scroll(owner, p.x, p.y, e.scrollingDeltaX, e.scrollingDeltaY,
              modifiers(e));
}
- (void)keyDown:(NSEvent *)e {
  GPWindow *owner = self.owner;
  if (!owner || owner.closing) return;
  resize_surface(owner);
  /* Command chords remain application shortcuts. Everything else is offered
   * to AppKit so dead keys and input methods can compose. */
  if (owner.ime_enabled &&
      (e.modifierFlags & NSEventModifierFlagCommand) == 0) {
    self.last_modifiers = e.modifierFlags;
    self.last_key_code = e.keyCode;
    self.last_is_repeat = e.isARepeat;
    self.ime_in_keydown = YES;
    self.ime_keydown_outcome = 0;
    [self interpretKeyEvents:@[e]];
    self.ime_in_keydown = NO;
    self.ime_keydown_outcome = 0;
    self.last_is_repeat = NO;
    return;
  }
  [self key:e kind:10];
}
- (void)keyUp:(NSEvent *)e { [self key:e kind:11]; }
- (void)key:(NSEvent *)e kind:(int)kind {
  GPWindow *owner = self.owner;
  if (!owner || owner.closing) return;
  resize_surface(owner);
  emit_key(owner, kind, modifiers(e), (int)e.keyCode, e.isARepeat,
           e.charactersIgnoringModifiers ?: @"");
}
- (void)resetImeState {
  self.marked = NO;
  self.marked_text = nil;
  self.marked_range = NSMakeRange(NSNotFound, 0);
  self.marked_selection = NSMakeRange(NSNotFound, 0);
}
- (BOOL)resignFirstResponder {
  [self unmarkText];
  return [super resignFirstResponder];
}
/* NSTextInputClient. The app owns the document; these callbacks only publish
 * an ordered composition transaction and never edit a document here. */
- (BOOL)hasMarkedText { return self.marked; }
- (NSRange)markedRange {
  return self.marked ? self.marked_range : NSMakeRange(NSNotFound, 0);
}
- (NSRange)selectedRange {
  return self.marked ? self.marked_selection : NSMakeRange(NSNotFound, 0);
}
- (NSArray<NSAttributedStringKey> *)validAttributesForMarkedText {
  return @[];
}
- (NSAttributedString *)attributedSubstringForProposedRange:(NSRange)range
                                                actualRange:(NSRangePointer)actualRange {
  (void)range;
  if (actualRange) *actualRange = NSMakeRange(NSNotFound, 0);
  return nil;
}
- (NSUInteger)characterIndexForPoint:(NSPoint)point {
  (void)point;
  return NSNotFound;
}
- (NSRect)firstRectForCharacterRange:(NSRange)range
                         actualRange:(NSRangePointer)actualRange {
  (void)range;
  if (actualRange) {
    *actualRange = self.marked ? self.marked_range : NSMakeRange(NSNotFound, 0);
  }
  NSRect caret = self.owner ? self.owner.ime_caret : NSZeroRect;
  if (!isfinite(NSMinX(caret)) || !isfinite(NSMinY(caret)) ||
      !isfinite(NSWidth(caret)) || !isfinite(NSHeight(caret)) ||
      NSWidth(caret) <= 0 || NSHeight(caret) <= 0) {
    caret = NSMakeRect(0, 0, 1, 18);
  }
  NSRect in_window = [self convertRect:caret toView:nil];
  return self.window ? [self.window convertRectToScreen:in_window] : in_window;
}
- (void)setMarkedText:(id)string selectedRange:(NSRange)selectedRange
      replacementRange:(NSRange)replacementRange {
  (void)replacementRange;
  GPWindow *owner = self.owner;
  if (!owner || owner.closing || !owner.ime_enabled) return;
  NSString *text = [string isKindOfClass:NSString.class]
      ? string
      : ([string isKindOfClass:NSAttributedString.class]
          ? [(NSAttributedString *)string string] : nil);
  if (!text || text.length == 0) {
    [self unmarkText];
    return;
  }
  if (!self.marked) {
    self.marked = YES;
    emit_composition(owner, 0, @"", 0);
  }
  if (selectedRange.location == NSNotFound ||
      selectedRange.location > text.length) {
    selectedRange.location = text.length;
  }
  if (selectedRange.length > text.length - selectedRange.location) {
    selectedRange.length = text.length - selectedRange.location;
  }
  self.marked_text = text;
  self.marked_range = NSMakeRange(0, text.length);
  self.marked_selection = selectedRange;
  emit_composition(owner, 1, text, selectedRange.location);
}
- (void)unmarkText {
  GPWindow *owner = self.owner;
  BOOL had_marked = self.marked;
  [self resetImeState];
  if (had_marked && owner && !owner.closing && owner.ime_enabled) {
    if (self.ime_in_keydown) self.ime_keydown_outcome = 2;
    emit_composition(owner, 3, @"", 0);
  }
}
- (void)insertText:(id)string replacementRange:(NSRange)replacementRange {
  (void)replacementRange;
  GPWindow *owner = self.owner;
  if (!owner || owner.closing || !owner.ime_enabled) return;
  NSString *text = [string isKindOfClass:NSString.class]
      ? string
      : ([string isKindOfClass:NSAttributedString.class]
          ? [(NSAttributedString *)string string] : nil);
  if (!text) return;
  if (self.ime_in_keydown) self.ime_keydown_outcome = 1;
  [self resetImeState];
  emit_composition(owner, 2, text, 0);
}
- (void)doCommandBySelector:(SEL)selector {
  int code = -1;
  NSUInteger mods = self.last_modifiers;
  NSUInteger nav_mask = NSEventModifierFlagShift | NSEventModifierFlagOption |
                        NSEventModifierFlagControl | NSEventModifierFlagCommand;
  NSUInteger mod_mask = NSEventModifierFlagControl | NSEventModifierFlagCommand;
  if (selector == @selector(insertNewline:) ||
      selector == @selector(insertNewlineIgnoringFieldEditor:) ||
      selector == @selector(insertLineBreak:)) {
    code = 36;
  } else if (selector == @selector(cancelOperation:)) {
    code = 53;
  } else if (selector == @selector(deleteBackward:) ||
             selector == @selector(deleteBackwardByDecomposingPreviousCharacter:)) {
    code = 51;
  } else if (selector == @selector(deleteWordBackward:)) {
    code = 51;
    mods = (mods & ~mod_mask) | NSEventModifierFlagOption;
  } else if (selector == @selector(deleteForward:) ||
             selector == @selector(delete:)) {
    code = 117;
  } else if (selector == @selector(deleteWordForward:)) {
    code = 117;
    mods = (mods & ~mod_mask) | NSEventModifierFlagOption;
  } else if (selector == @selector(moveLeft:) ||
             selector == @selector(moveBackward:)) {
    code = 123;
    mods &= ~nav_mask;
  } else if (selector == @selector(moveLeftAndModifySelection:) ||
             selector == @selector(moveBackwardAndModifySelection:)) {
    code = 123;
    mods = (mods & ~nav_mask) | NSEventModifierFlagShift;
  } else if (selector == @selector(moveWordLeft:) ||
             selector == @selector(moveWordBackward:)) {
    code = 123;
    mods = (mods & ~nav_mask) | NSEventModifierFlagOption;
  } else if (selector == @selector(moveWordLeftAndModifySelection:) ||
             selector == @selector(moveWordBackwardAndModifySelection:)) {
    code = 123;
    mods = (mods & ~nav_mask) | NSEventModifierFlagOption | NSEventModifierFlagShift;
  } else if (selector == @selector(moveRight:) ||
             selector == @selector(moveForward:)) {
    code = 124;
    mods &= ~nav_mask;
  } else if (selector == @selector(moveRightAndModifySelection:) ||
             selector == @selector(moveForwardAndModifySelection:)) {
    code = 124;
    mods = (mods & ~nav_mask) | NSEventModifierFlagShift;
  } else if (selector == @selector(moveWordRight:) ||
             selector == @selector(moveWordForward:)) {
    code = 124;
    mods = (mods & ~nav_mask) | NSEventModifierFlagOption;
  } else if (selector == @selector(moveWordRightAndModifySelection:) ||
             selector == @selector(moveWordForwardAndModifySelection:)) {
    code = 124;
    mods = (mods & ~nav_mask) | NSEventModifierFlagOption | NSEventModifierFlagShift;
  } else if (selector == @selector(moveDown:)) {
    code = 125;
  } else if (selector == @selector(moveDownAndModifySelection:)) {
    code = 125;
    mods |= NSEventModifierFlagShift;
  } else if (selector == @selector(moveUp:)) {
    code = 126;
  } else if (selector == @selector(moveUpAndModifySelection:)) {
    code = 126;
    mods |= NSEventModifierFlagShift;
  } else if (selector == @selector(moveToBeginningOfLine:) ||
             selector == @selector(moveToLeftEndOfLine:) ||
             selector == @selector(moveToBeginningOfParagraph:) ||
             selector == @selector(moveToBeginningOfDocument:) ||
             selector == @selector(scrollToBeginningOfDocument:)) {
    code = 115;
    mods &= ~nav_mask;
  } else if (selector == @selector(moveToBeginningOfLineAndModifySelection:) ||
             selector == @selector(moveToLeftEndOfLineAndModifySelection:) ||
             selector == @selector(moveToBeginningOfParagraphAndModifySelection:) ||
             selector == @selector(moveToBeginningOfDocumentAndModifySelection:)) {
    code = 115;
    mods = (mods & ~nav_mask) | NSEventModifierFlagShift;
  } else if (selector == @selector(moveToEndOfLine:) ||
             selector == @selector(moveToRightEndOfLine:) ||
             selector == @selector(moveToEndOfParagraph:) ||
             selector == @selector(moveToEndOfDocument:) ||
             selector == @selector(scrollToEndOfDocument:)) {
    code = 119;
    mods &= ~nav_mask;
  } else if (selector == @selector(moveToEndOfLineAndModifySelection:) ||
             selector == @selector(moveToRightEndOfLineAndModifySelection:) ||
             selector == @selector(moveToEndOfParagraphAndModifySelection:) ||
             selector == @selector(moveToEndOfDocumentAndModifySelection:)) {
    code = 119;
    mods = (mods & ~nav_mask) | NSEventModifierFlagShift;
  } else if (selector == @selector(scrollPageUp:) ||
             selector == @selector(pageUp:)) {
    code = 116;
  } else if (selector == @selector(pageUpAndModifySelection:)) {
    code = 116;
    mods |= NSEventModifierFlagShift;
  } else if (selector == @selector(scrollPageDown:) ||
             selector == @selector(pageDown:)) {
    code = 121;
  } else if (selector == @selector(pageDownAndModifySelection:)) {
    code = 121;
    mods |= NSEventModifierFlagShift;
  } else if (selector == @selector(insertTab:) ||
             selector == @selector(insertTabIgnoringFieldEditor:)) {
    code = 48;
  } else if (selector == @selector(insertBacktab:)) {
    code = 48;
    mods |= NSEventModifierFlagShift;
  }
  GPWindow *owner = self.owner;
  if (code < 0 || !owner || owner.closing) return;
  int repeat = self.ime_in_keydown && self.last_is_repeat ? 1 : 0;
  /* A synthetic or fallback key path may deliver Enter/Escape as commands
   * without the input method committing first. Resolve marked text on the
   * initial press, and suppress auto-repeat resolution while held. */
  if (code == 36 && self.marked) {
    if (!repeat) {
      [self insertText:self.marked_text replacementRange:self.marked_range];
    }
    return;
  }
  if (code == 53 && self.marked) {
    if (!repeat) {
      [self unmarkText];
    }
    return;
  }
  /* Enter commits and Escape cancels inside the IME. Do not forward the same
   * key as an application command after that terminal callback. */
  if (code == 36 && self.ime_keydown_outcome == 1) {
    self.ime_keydown_outcome = 0;
    return;
  }
  if (code == 53 && self.ime_keydown_outcome == 2) {
    self.ime_keydown_outcome = 0;
    return;
  }
  emit_key(owner, 10, modifier_bits(mods), code, repeat, @"");
}
@end
@interface GPApplicationDelegate : NSObject <NSApplicationDelegate>
@end
@implementation GPApplicationDelegate
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
  (void)sender;
  if (state == 1) { state = 2; emit(nil, 15, 0, 0, 0, 0, 0); }
  return NSTerminateCancel;
}
@end
static GPApplicationDelegate *app_delegate;
static NSPasteboard *clipboard_pasteboard(void) {
#ifdef GPUI_TESTING
  if (test_clipboard) return test_clipboard;
#endif
  return NSPasteboard.generalPasteboard;
}
static void destroy(GPWindow *w) {
  w.closing = YES;
  // Drop queued callbacks for this generation before the terminal notification.
  NSIndexSet *indices = [events indexesOfObjectsPassingTest:^BOOL(NSDictionary *e, NSUInteger i, BOOL *stop) {
    (void)i; (void)stop; return [e[@"token"] longLongValue] == w.token;
  }];
  [events removeObjectsAtIndexes:indices];
  NSIndexSet *text_indices = [text_events indexesOfObjectsPassingTest:^BOOL(NSDictionary *e, NSUInteger i, BOOL *stop) {
    (void)i; (void)stop; return [e[@"token"] longLongValue] == w.token;
  }];
  [text_events removeObjectsAtIndexes:text_indices];
  w.text_armed = NO;
  w.text_epoch = 0;
  w.text_armed_sequence = 0;
  if (captured_window == w.token) clear_capture();
  w.window.delegate = nil;
  ((GPView *)w.window.contentView).owner = nil;
  w.window.contentView.layer = nil;
  w.surface = nil;
  [w.window close];
  emit(w, 13, 0, 0, 0, 0, 0);
  [windows removeObjectForKey:@(w.token)];
  w.window = nil;
}
static int setup_gpu(void) {
  white_mask_texture = nil;
  device = MTLCreateSystemDefaultDevice();
  if (!device) return 16;
  queue = [device newCommandQueue];
  NSString *source =
    @"#include <metal_stdlib>\n"
     "using namespace metal;\n"
     "struct V { float4 p,c; float2 uv; uint mode,pad; float4 shape; };\n"
     "struct O { float4 p [[position]]; float4 c; float2 uv; uint mode [[flat]]; float4 shape [[flat]]; };\n"
     "vertex O vmain(const device V *v [[buffer(0)]], uint i [[vertex_id]]) { "
       "return {v[i].p,v[i].c,v[i].uv,v[i].mode,v[i].shape}; }\n"
     "float sdf(float2 p,float2 half_size,float r) { "
       "float2 q=abs(p)-half_size+r; return length(max(q,0.0))+min(max(q.x,q.y),0.0)-r; }\n"
     "float coverage(float d) { float aa=max(fwidth(d),0.0001); return 1.0-smoothstep(-0.5*aa,0.5*aa,d); }\n"
     "float4 weighted(float4 c) { return float4(c.rgb*c.a,c.a); }\n"
     "float4 sample_straight_image(texture2d<float> t,float2 uv) { "
       "int2 hi=int2(t.get_width(),t.get_height())-1; "
       "float2 p=uv*float2(hi+1)-.5; int2 a=int2(floor(p)); float2 f=fract(p); "
       "float4 u=mix(weighted(t.read(uint2(clamp(a,int2(0),hi)))),"
           "weighted(t.read(uint2(clamp(a+int2(1,0),int2(0),hi)))),f.x); "
       "float4 v=mix(weighted(t.read(uint2(clamp(a+int2(0,1),int2(0),hi)))),"
           "weighted(t.read(uint2(clamp(a+1,int2(0),hi)))),f.x); "
       "float4 c=mix(u,v,f.y); if(c.a>0.) c.rgb/=c.a; return c; }\n"
     "fragment float4 fmain(O o [[stage_in]], texture2d<float> image [[texture(0)]]) { "
       "constexpr sampler s(coord::normalized,address::clamp_to_edge,filter::linear); "
       "if(o.mode==4u) { float4 rgba=sample_straight_image(image,o.uv); return float4(rgba.rgb,rgba.a*o.c.a); } "
       "if(o.mode==1u) return float4(o.c.rgb,o.c.a*image.sample(s,o.uv).r); "
       "if(o.mode==2u || o.mode==3u) { "
         "float2 h=o.shape.xy*.5, p=(o.uv-.5)*o.shape.xy; "
         "float r=min(o.shape.z,min(h.x,h.y)), b=o.shape.w; "
         "float outer=coverage(sdf(p,h,r)), inner=0.; "
         "if(o.mode==3u && b<min(h.x,h.y)) inner=coverage(sdf(p,h-b,max(r-b,0.))); "
         "return float4(o.c.rgb,o.c.a*max(outer-inner,0.)); } "
       "return o.c; }";
  NSError *error = nil;
  id<MTLLibrary> library = [device newLibraryWithSource:source options:nil error:&error];
  if (!library || !queue) return 16;
  MTLRenderPipelineDescriptor *desc = [MTLRenderPipelineDescriptor new];
  desc.vertexFunction = [library newFunctionWithName:@"vmain"];
  desc.fragmentFunction = [library newFunctionWithName:@"fmain"];
  MTLRenderPipelineColorAttachmentDescriptor *color = desc.colorAttachments[0];
  color.pixelFormat = MTLPixelFormatBGRA8Unorm;
  color.blendingEnabled = YES;
  color.sourceRGBBlendFactor = MTLBlendFactorSourceAlpha;
  color.destinationRGBBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
  color.sourceAlphaBlendFactor = MTLBlendFactorOne;
  color.destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
  pipeline = [device newRenderPipelineStateWithDescriptor:desc error:&error];
  if (!pipeline) return 16;
  MTLTextureDescriptor *white_desc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:1 height:1 mipmapped:NO];
  white_desc.usage = MTLTextureUsageShaderRead;
  white_desc.storageMode = MTLStorageModeShared;
  white_mask_texture = [device newTextureWithDescriptor:white_desc];
  if (!white_mask_texture) return 16;
  const uint8_t white = 255;
  [white_mask_texture replaceRegion:MTLRegionMake2D(0,0,1,1) mipmapLevel:0 withBytes:&white bytesPerRow:1];
  return 0;
}
static int recover_renderer(void) {
  /* Frames are submitted synchronously, so no command buffer retains a layer
   * or drawable when this operation begins. Replace the shared device graph,
   * then attach the new device to every live window before publishing success. */
  clear_capture();
  for (NSDictionary<NSNumber *, GPImageFrame *> *frames in image_frames.allValues)
    for (GPImageFrame *frame in frames.allValues) frame.texture = nil;
  pipeline = nil;
  queue = nil;
  device = nil;
  white_mask_texture = nil;
  int status = setup_gpu();
  if (status) {
    pipeline = nil;
    queue = nil;
    device = nil;
    white_mask_texture = nil;
    return status;
  }
  for (GPWindow *window in windows.allValues) {
    window.surface.device = device;
    resize_surface(window);
  }
  return 0;
}
typedef struct { float position[4], color[4], uv[2]; uint32_t mode, padding; float shape[4]; } Vertex;
_Static_assert(sizeof(Vertex) == 64 && offsetof(Vertex, shape) == 48, "Metal vertex layout");
typedef struct { Vertex v[6]; MTLScissorRect clip; NSUInteger texture_index; } Draw;
static double n(NSDictionary *d, NSString *key) { return [d[key] doubleValue]; }
static CGRect rect(NSDictionary *d) { return CGRectMake(n(d,@"x"), n(d,@"y"), n(d,@"width"), n(d,@"height")); }
static BOOL valid_json_number(id value) {
  return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID() && isfinite([value doubleValue]);
}
static BOOL valid_json_numeric_fields(NSDictionary *object, NSArray<NSString *> *keys) {
  if (![object isKindOfClass:NSDictionary.class]) return NO;
  for (NSString *key in keys) if (!valid_json_number(object[key])) return NO;
  return YES;
}
static int text_native_status(int status) {
  if (status == 3 || status == 17) return 13;
  if (status == 7 || status == 11 || status == 12 || status == 15 || status == 16) return 5;
  if (status == 14 || status == 8 || status == 10 || status == 2) return 9;
  return status ? 16 : 0;
}
static id<MTLTexture> text_mask_texture(NSString *text, NSString *family, int weight, double font_size, double scale,
                                        CGRect bounds, NSPoint origin, CGRect *draw_bounds,
                                        float uv[4], BOOL *empty, int *error) {
  NSData *utf8 = nil;
  *empty = NO;
  *error = 0;
  if (![text isKindOfClass:NSString.class] || text.length > 4096 ||
      !isfinite(font_size) || font_size <= 0 || font_size > (family ? 512 : 32) ||
      !isfinite(scale) || scale < 1 || scale > 8) {
    *error = 5; return nil;
  }
  utf8 = [text dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
  if (!utf8 || utf8.length > 4096) { *error = 5; return nil; }
  GpuiMacosTextMask mask = {0};
  NSData *font = family ? [family dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO] : nil;
  if (family && (!font || font.length == 0 || font.length > 256 ||
      memchr(font.bytes, 0, font.length))) { *error = 5; return nil; }
  int native_status = family
      ? gpui_macos_text_raster_styled_v1(utf8.bytes, (int32_t)utf8.length,
          font.bytes, (int32_t)font.length, weight, font_size, scale, &mask)
      : gpui_macos_text_raster_v1(utf8.bytes, (int32_t)utf8.length, font_size, scale, &mask);
  if (native_status) { *error = text_native_status(native_status); gpui_macos_text_raster_free(&mask); return nil; }
  if (!mask.width || !mask.height || !mask.pixels) {
    *empty = YES; gpui_macos_text_raster_free(&mask); return nil;
  }
  if (mask.width > 16384 || mask.height > 2048 || (int64_t)mask.width * mask.height > 8 * 1024 * 1024 || mask.stride < mask.width) {
    *error = 13; gpui_macos_text_raster_free(&mask); return nil;
  }
  double left = origin.x + mask.left, top = origin.y + mask.top;
  double right = left + (double)mask.width / scale, bottom = top + (double)mask.height / scale;
  if (!isfinite(left) || !isfinite(top) || !isfinite(right) || !isfinite(bottom)) {
    *error = 5; gpui_macos_text_raster_free(&mask); return nil;
  }
  double crop_left = MAX(0, ceil((CGRectGetMinX(bounds) - left) * scale - 0.5));
  double crop_top = MAX(0, ceil((CGRectGetMinY(bounds) - top) * scale - 0.5));
  double crop_right = MIN(mask.width, ceil((CGRectGetMaxX(bounds) - left) * scale - 0.5));
  double crop_bottom = MIN(mask.height, ceil((CGRectGetMaxY(bounds) - top) * scale - 0.5));
  if (crop_right <= crop_left || crop_bottom <= crop_top) {
    *empty = YES; gpui_macos_text_raster_free(&mask); return nil;
  }
  NSUInteger x0 = (NSUInteger)crop_left, y0 = (NSUInteger)crop_top;
  NSUInteger width = (NSUInteger)(crop_right - crop_left), height = (NSUInteger)(crop_bottom - crop_top);
  if ((int64_t)width * height > 8 * 1024 * 1024) { *error = 13; gpui_macos_text_raster_free(&mask); return nil; }
  NSMutableData *cropped = [NSMutableData dataWithLength:width * height];
  if (!cropped) { *error = 13; gpui_macos_text_raster_free(&mask); return nil; }
  const uint8_t *source = mask.pixels;
  uint8_t *destination = cropped.mutableBytes;
  for (NSUInteger y = 0; y < height; y++)
    memcpy(destination + y * width, source + (y0 + y) * (NSUInteger)mask.stride + x0, width);
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:width height:height mipmapped:NO];
  descriptor.usage = MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> texture = [device newTextureWithDescriptor:descriptor];
  if (!texture) { *error = 13; gpui_macos_text_raster_free(&mask); return nil; }
  [texture replaceRegion:MTLRegionMake2D(0,0,width,height) mipmapLevel:0 withBytes:cropped.bytes bytesPerRow:width];
  *draw_bounds = CGRectMake(left + (double)x0 / scale, top + (double)y0 / scale,
                            (double)width / scale, (double)height / scale);
  uv[0] = 0; uv[1] = 0; uv[2] = 1; uv[3] = 1;
  gpui_macos_text_raster_free(&mask);
  return texture;
}
static BOOL valid_rect(NSDictionary *value) {
  return valid_json_numeric_fields(value, @[@"x", @"y", @"width", @"height"]) &&
    fabs(n(value,@"x")) <= 1e9 && fabs(n(value,@"y")) <= 1e9 &&
    n(value,@"width") >= 0 && n(value,@"width") <= 1e9 &&
    n(value,@"height") >= 0 && n(value,@"height") <= 1e9;
}
static BOOL exact_int(id value, int minimum, int maximum) {
  return valid_json_number(value) && [value doubleValue] >= minimum &&
    [value doubleValue] <= maximum && trunc([value doubleValue]) == [value doubleValue];
}
static NSNumber *resource_key(id value) {
  if (!valid_json_number(value)) return nil;
  // Canonical resource IDs are serialized as unsigned decimal integers. Parse
  // the exact NSNumber string so IDs above double's precision cannot alias.
  NSString *text = [value stringValue];
  const char *input = text.UTF8String;
  if (!input || !*input) return nil;
  uint64_t id_value = 0;
  for (const unsigned char *p = (const unsigned char *)input; *p; ++p) {
    if (*p < '0' || *p > '9' || id_value > (UINT64_MAX - (*p - '0')) / 10) return nil;
    id_value = id_value * 10 + (*p - '0');
  }
  return @(id_value);
}
static id<MTLTexture> image_texture(GPImageFrame *frame) {
  if (frame.texture) return frame.texture;
  MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
      width:frame.width height:frame.height mipmapped:NO];
  d.usage = MTLTextureUsageShaderRead;
  d.storageMode = MTLStorageModeShared;
  id<MTLTexture> texture = [device newTextureWithDescriptor:d];
  if (texture) [texture replaceRegion:MTLRegionMake2D(0,0,frame.width,frame.height)
      mipmapLevel:0 withBytes:frame.pixels.bytes bytesPerRow:4*frame.width];
  return frame.texture = texture;
}
static int present(GPWindow *w, const uint8_t *bytes, int32_t len, int abi, BOOL capture) {
  if (!device || !queue || !pipeline) return 16;
  NSDictionary *scene = [NSJSONSerialization JSONObjectWithData:[NSData dataWithBytes:bytes length:len] options:0 error:nil];
  if (![scene isKindOfClass:NSDictionary.class] || !exact_int(scene[@"schema_version"],1,1) ||
      !valid_rect(scene[@"viewport"]) || !valid_json_number(scene[@"scale"])) return 5;
  NSArray *resources = scene[@"resources"], *clip_chains = scene[@"clip_chains"];
  if (![resources isKindOfClass:NSArray.class] || ![clip_chains isKindOfClass:NSArray.class]) return 5;
  if (resources.count && abi < 5) return 9;
  if (resources.count > 65536 || clip_chains.count > 65536) return 13;
  NSMutableDictionary<NSNumber *,NSDictionary *> *resource_metadata = [NSMutableDictionary new];
  for (id value in resources) {
    if (![value isKindOfClass:NSDictionary.class]) return 5;
    NSDictionary *entry = value;
    if (![entry[@"kind"] isEqual:@"image"]) return 9;
    NSNumber *key = resource_key(entry[@"id"]);
    if (!key || resource_metadata[key] || !exact_int(entry[@"frame_count"],1,256) ||
        !exact_int(entry[@"pixel_width"],1,16384) || !exact_int(entry[@"pixel_height"],1,16384)) return 5;
    resource_metadata[key]=entry;
  }
  NSMutableDictionary<NSNumber *,NSArray *> *clip_metadata = [NSMutableDictionary new];
  NSUInteger rect_count = 0;
  for (id value in clip_chains) {
    if (![value isKindOfClass:NSDictionary.class]) return 5;
    NSDictionary *chain=value;
    if (!exact_int(chain[@"id"], INT32_MIN, INT32_MAX) || clip_metadata[chain[@"id"]] ||
        ![chain[@"rects"] isKindOfClass:NSArray.class]) return 5;
    NSArray *rects=chain[@"rects"];
    if (rects.count > 65536 - rect_count) return 13;
    rect_count+=rects.count;
    for (id rectangle in rects) if (!valid_rect(rectangle)) return 5;
    clip_metadata[chain[@"id"]]=rects;
  }
  resize_surface(w);
  CGRect viewport = rect(scene[@"viewport"]);
  if (viewport.origin.x != 0 || viewport.origin.y != 0 || viewport.size.width <= 0 || viewport.size.height <= 0 ||
      viewport.size.width != w.window.contentView.bounds.size.width || viewport.size.height != w.window.contentView.bounds.size.height ||
      n(scene,@"scale") != w.scale) return 5;
  NSArray *items = scene[@"items"];
  if (![items isKindOfClass:NSArray.class]) return 5;
  if (items.count > 65536) return 13;
  NSMutableData *data = [NSMutableData dataWithLength:sizeof(Draw) * items.count];
  if (!data) return 13;
  Draw *draws = data.mutableBytes;
  NSMutableArray<id<MTLTexture>> *textures = [NSMutableArray new];
  if (!white_mask_texture) return 16;
  [textures addObject:white_mask_texture];
  NSUInteger count = 0;
  NSUInteger text_allocation = 0;
  for (NSDictionary *item in items) {
    if (![item isKindOfClass:NSDictionary.class]) return 5;
    NSString *kind = item[@"kind"];
    if (![kind isKindOfClass:NSString.class]) return 5;
    BOOL styled = [kind isEqual:@"styled_text_run"];
    BOOL is_text_run = styled || [kind isEqual:@"text_run"];
    BOOL is_text = is_text_run || [kind isEqual:@"text"];
    BOOL is_paint = [kind isEqual:@"paint"], is_image = [kind isEqual:@"image"];
    if ((!is_text && !is_paint && !is_image && ![kind isEqual:@"quad"]) ||
        (is_paint && abi < 4) || (is_image && abi < 5) || (styled && abi < 6)) return 9;
    NSDictionary *shape = is_paint ? item[@"shape"] : nil;
    NSDictionary *fill = is_paint ? item[@"fill"] : nil;
    if (is_paint && (![shape isKindOfClass:NSDictionary.class] ||
        ![fill isKindOfClass:NSDictionary.class])) return 5;
    NSDictionary *bounds_value = is_paint ? shape[@"bounds"] : item[@"bounds"];
    if (!valid_rect(bounds_value)) return 5;
    CGRect item_bounds = rect(bounds_value), bounds = item_bounds, clip = viewport;
    NSDictionary *transform = item[@"transform"], *color = is_paint ? fill[@"color"] : item[@"color"];
    if (!valid_json_numeric_fields(transform, @[@"a", @"b", @"c", @"d", @"tx", @"ty"]) ||
        (!is_image && !valid_json_numeric_fields(color, @[@"red", @"green", @"blue", @"alpha"])) ||
        !valid_json_number(item[@"opacity"])) return 5;
    float uv[4] = {0, 0, 1, 1};
    NSUInteger texture_index = 0;
    uint32_t mode=0;
    double radius=0, border=0;
    if (is_paint) {
      NSString *paint_kind=shape[@"kind"];
      if ((![paint_kind isEqual:@"rounded_quad"] && ![paint_kind isEqual:@"rounded_border"]) ||
          ![fill[@"kind"] isEqual:@"float_solid"]) return 9;
      if (!valid_json_number(shape[@"radius"]) || n(shape,@"radius") < 0) return 5;
      radius=n(shape,@"radius");
      if ([paint_kind isEqual:@"rounded_border"]) {
        if (!valid_json_number(shape[@"border_width"]) || (border=n(shape,@"border_width")) < 0) return 5;
        if (border == 0) continue;
        mode=3;
      } else mode=2;
    }
    if (is_image) {
      NSNumber *key=resource_key(item[@"resource_id"]);
      NSDictionary *metadata=key ? resource_metadata[key] : nil;
      if (!metadata || !exact_int(item[@"frame_index"],0,[metadata[@"frame_count"] intValue]-1) ||
          !valid_rect(item[@"image_bounds"])) return 5;
      GPImageFrame *frame=image_frames[key][item[@"frame_index"]];
      if (!frame || frame.width != [metadata[@"pixel_width"] unsignedIntegerValue] ||
          frame.height != [metadata[@"pixel_height"] unsignedIntegerValue]) return 5;
      bounds=CGRectIntersection(item_bounds,rect(item[@"image_bounds"]));
      if (CGRectIsEmpty(bounds) || CGRectIsNull(bounds)) continue;
      double bw=CGRectGetWidth(item_bounds), bh=CGRectGetHeight(item_bounds);
      uv[0]=(float)((CGRectGetMinX(bounds)-CGRectGetMinX(item_bounds))/bw);
      uv[1]=(float)((CGRectGetMinY(bounds)-CGRectGetMinY(item_bounds))/bh);
      uv[2]=(float)((CGRectGetMaxX(bounds)-CGRectGetMinX(item_bounds))/bw);
      uv[3]=(float)((CGRectGetMaxY(bounds)-CGRectGetMinY(item_bounds))/bh);
      id<MTLTexture> texture=image_texture(frame);
      if (!texture) return 13;
      [textures addObject:texture];
      texture_index=textures.count-1; mode=4;
    }
    if (is_text) {
      NSDictionary *origin_value = is_text_run ? item[@"text_origin"] : nil;
      NSString *family = styled ? item[@"font_family"] : nil;
      if ((is_text_run && !valid_json_numeric_fields(origin_value, @[@"x", @"y"])) ||
          ![item[@"text"] isKindOfClass:NSString.class] || !valid_json_number(item[@"font_size"]) ||
          (styled && (![family isKindOfClass:NSString.class] || !exact_int(item[@"font_weight"],1,1000)))) return 5;
      double origin_x = is_text_run ? n(origin_value, @"x") : CGRectGetMinX(item_bounds);
      double origin_y = is_text_run ? n(origin_value, @"y") : CGRectGetMinY(item_bounds);
      if (!isfinite(origin_x) || !isfinite(origin_y) || fabs(origin_x) > 1e9 || fabs(origin_y) > 1e9 ||
          CGRectGetWidth(item_bounds) > (styled ? 8192 : 2048) ||
          CGRectGetHeight(item_bounds) > (styled ? 1024 : 128)) return 13;
      double font_size = n(item, @"font_size");
      if (font_size <= 0 || font_size > (styled ? 512 : 32)) return 5;
      CGRect text_bounds = item_bounds;
      BOOL empty = NO;
      int text_error = 0;
      id<MTLTexture> texture = text_mask_texture(item[@"text"], family, [item[@"font_weight"] intValue],
          font_size, w.scale, item_bounds, NSMakePoint(origin_x, origin_y), &text_bounds, uv, &empty, &text_error);
      if (text_error) return text_error;
      if (empty) continue;
      NSUInteger allocation = (NSUInteger)texture.width * texture.height;
      if (allocation > 8 * 1024 * 1024 - text_allocation) return 13;
      text_allocation += allocation;
      bounds = text_bounds;
      [textures addObject:texture];
      texture_index = textures.count - 1; mode=1;
    }
    id clip_id=item[@"clip_chain_id"];
    if (clip_id != NSNull.null) {
      if (!exact_int(clip_id, INT32_MIN, INT32_MAX) || !clip_metadata[clip_id]) return 5;
      for (NSDictionary *r in clip_metadata[clip_id]) clip=CGRectIntersection(clip,rect(r));
    }
    if (CGRectIsEmpty(clip) || CGRectIsNull(clip)) continue;
    double s = w.scale;
    // A scissor pixel is covered when its sample center (i + 0.5) lies in the
    // logical half-open clip. Convert both edges against that sample lattice.
    long long left_i = (long long)ceil(CGRectGetMinX(clip)*s - 0.5);
    long long top_i = (long long)ceil(CGRectGetMinY(clip)*s - 0.5);
    long long right_i = (long long)ceil(CGRectGetMaxX(clip)*s - 0.5);
    long long bottom_i = (long long)ceil(CGRectGetMaxY(clip)*s - 0.5);
    long long width_i = (long long)w.surface.drawableSize.width;
    long long height_i = (long long)w.surface.drawableSize.height;
    if (left_i < 0) left_i = 0; if (top_i < 0) top_i = 0;
    if (right_i < 0) right_i = 0; if (bottom_i < 0) bottom_i = 0;
    if (left_i > width_i) left_i = width_i; if (right_i > width_i) right_i = width_i;
    if (top_i > height_i) top_i = height_i; if (bottom_i > height_i) bottom_i = height_i;
    if (right_i <= left_i || bottom_i <= top_i) continue;
    NSUInteger left = (NSUInteger)left_i, top = (NSUInteger)top_i;
    NSUInteger right = (NSUInteger)right_i, bottom = (NSUInteger)bottom_i;
    Draw *draw = &draws[count++];
    draw->clip = (MTLScissorRect){left,top,right-left,bottom-top};
    draw->texture_index = texture_index;
    NSDictionary *t = transform, *c = color;
    double opacity = n(item, @"opacity");
    const double color_max = is_paint ? 1.0 : 255.0;
    double red = is_image ? 1 : n(c, @"red")/color_max, green = is_image ? 1 : n(c, @"green")/color_max;
    double blue = is_image ? 1 : n(c, @"blue")/color_max, alpha = is_image ? 1 : n(c, @"alpha")/color_max;
    if (opacity < 0 || opacity > 1 || red < 0 || red > 1 || green < 0 || green > 1 ||
        blue < 0 || blue > 1 || alpha < 0 || alpha > 1) return 5;
    double xs[] = {CGRectGetMinX(bounds),CGRectGetMaxX(bounds),CGRectGetMinX(bounds),CGRectGetMinX(bounds),CGRectGetMaxX(bounds),CGRectGetMaxX(bounds)};
    double ys[] = {CGRectGetMinY(bounds),CGRectGetMinY(bounds),CGRectGetMaxY(bounds),CGRectGetMaxY(bounds),CGRectGetMinY(bounds),CGRectGetMaxY(bounds)};
    float us[] = {uv[0], uv[2], uv[0], uv[0], uv[2], uv[2]};
    float vs[] = {uv[1], uv[1], uv[3], uv[3], uv[1], uv[3]};
    for (int i = 0; i < 6; i++) {
      double x = n(t,@"a")*xs[i] + n(t,@"c")*ys[i] + n(t,@"tx");
      double y = n(t,@"b")*xs[i] + n(t,@"d")*ys[i] + n(t,@"ty");
      double px = 2*x/viewport.size.width-1, py = 1-2*y/viewport.size.height;
      if (!isfinite(px) || !isfinite(py) || fabs(px)>1e20 || fabs(py)>1e20) return 5;
      const float rw=(float)CGRectGetWidth(bounds), rh=(float)CGRectGetHeight(bounds);
      const float max_radius=MIN(rw,rh)*.5f;
      draw->v[i] = (Vertex){{(float)px,(float)py,0,1}, {(float)red,(float)green,(float)blue,(float)(alpha*opacity)},
        {us[i],vs[i]}, mode, 0, {rw,rh,(float)MIN(radius,max_radius),(float)MIN(border,max_radius)}};
    }
  }
  // A window which opts into capture needs a blit-capable drawable.
  if (capture) w.surface.framebufferOnly = NO;
  id<CAMetalDrawable> drawable = [w.surface nextDrawable];
  if (!drawable) return 15;
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = drawable.texture;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0.035,0.05,0.075,1);
  id<MTLCommandBuffer> command = [queue commandBuffer];
  id<MTLRenderCommandEncoder> encoder = [command renderCommandEncoderWithDescriptor:pass];
  if (!command || !encoder) return 13;
  [encoder setRenderPipelineState:pipeline];
  for (NSUInteger i = 0; i < count; i++) {
    [encoder setScissorRect:draws[i].clip];
    [encoder setVertexBytes:draws[i].v length:sizeof(draws[i].v) atIndex:0];
    [encoder setFragmentTexture:textures[draws[i].texture_index] atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
  }
  [encoder endEncoding];
  BOOL read_pixels=capture;
#ifdef GPUI_TESTING
  read_pixels=YES;
#endif
  NSUInteger readback_width=0, readback_height=0, readback_stride=0;
  id<MTLBuffer> readback=nil;
  if (read_pixels) {
    readback_width=drawable.texture.width;
    readback_height=drawable.texture.height;
    readback_stride=((readback_width*4+255)/256)*256;
    if (!readback_width || !readback_height || readback_width > 16384 || readback_height > 16384 ||
        readback_stride > max_frame_bytes/readback_height) return 13;
    readback=[device newBufferWithLength:readback_stride*readback_height options:MTLResourceStorageModeShared];
    if (!readback) return 13;
    id<MTLBlitCommandEncoder> blit=[command blitCommandEncoder];
    if (!blit) return 16;
    [blit copyFromTexture:drawable.texture sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0)
      sourceSize:MTLSizeMake(readback_width,readback_height,1) toBuffer:readback destinationOffset:0
      destinationBytesPerRow:readback_stride destinationBytesPerImage:readback_stride*readback_height];
    [blit endEncoding];
  }
  [command presentDrawable:drawable];
  [command commit];
  // A completed command owns neither client bytes nor a borrowed readback.
  [command waitUntilCompleted];
  if (command.status == MTLCommandBufferStatusCompleted && read_pixels) {
    NSData *pixels=[NSData dataWithBytes:readback.contents length:readback_stride*readback_height];
    if (!pixels) return 13;
    if (capture) {
      captured_bgra=pixels; captured_window=w.token;
      captured_width=readback_width; captured_height=readback_height; captured_stride=readback_stride;
    }
#ifdef GPUI_TESTING
    frame_width=readback_width; frame_height=readback_height; frame_stride=readback_stride;
    frame_pixels=pixels; frame_window_token=w.token; frame_scale=w.scale;
#endif
  }
  return command.status == MTLCommandBufferStatusCompleted ? 0 : 16;
}
// LSUIElement bundles already have Accessory policy. AppKit returns NO when
// asked to set that same policy, so request a transition only when needed.
static BOOL ensure_background_policy(NSApplication *application) {
  if (application.activationPolicy != NSApplicationActivationPolicyAccessory &&
      ![application setActivationPolicy:NSApplicationActivationPolicyAccessory])
    return NO;
  return application.activationPolicy == NSApplicationActivationPolicyAccessory;
}

// Pump AppKit once when the framework queue is empty. The generic event pump
// and the text composition take operation share this wait; neither may pop an
// unrelated event out of order.
static int pump_native(double milliseconds) {
  if (!events.count) {
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:milliseconds/1000];
    NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:until inMode:NSDefaultRunLoopMode dequeue:YES];
    if (event) [NSApp sendEvent:event];
    [NSApp updateWindows];
  }
  if (overflow) { overflow = NO; return 13; }
  return 0;
}
static int32_t native_call(int32_t op, int64_t token, double x, double y, const uint8_t *bytes, int32_t len) {
  if (![NSThread isMainThread]) return 18;
  if (len < 0 || len > 16*1024*1024 || (len && !bytes)) return 5;
  @autoreleasepool {
    if (op == 1 || op == 17) {
      if (state) return state == 2 ? 19 : 12;
      int status = setup_gpu();
      if (status) { pipeline=nil; queue=nil; device=nil; return status; }
      [NSApplication sharedApplication];
      background_host = op == 17;
      if (background_host) {
        if (!ensure_background_policy(NSApp)) {
          white_mask_texture=nil; pipeline=nil; queue=nil; device=nil; background_host=NO;
          return 9;
        }
      } else {
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
      }
      app_delegate = [GPApplicationDelegate new]; NSApp.delegate = app_delegate;
      windows = [NSMutableDictionary new]; events = [NSMutableArray new]; current=nil; overflow=NO;
      image_frames=[NSMutableDictionary new]; image_bytes=image_count=0;
      clear_capture();
      text_events = [NSMutableArray new]; text_overflow=NO; next_text_epoch=0;
      [NSApp finishLaunching]; state = 1; host_epoch++;
      return 0;
    }
    if (op == 0) return token == host_epoch ? 0 : 10;
    if (op == 2) {
      if (!state) return 0;
      for (GPWindow *w in windows.allValues) destroy(w);
      image_frames=nil; image_bytes=image_count=0; clear_capture();
      events=nil; current=nil; text_result=nil; windows=nil; text_events=nil; text_overflow=NO; white_mask_texture=nil; pipeline=nil; queue=nil; device=nil;
#ifdef GPUI_TESTING
      [test_clipboard releaseGlobally]; test_clipboard=nil;
#endif
      NSApp.delegate=nil; app_delegate=nil; background_host=NO; state=0;
      return 0;
    }
    if (!state) return 1;
    if (op == 3) {
      if (state == 2) return 19;
      if (!isfinite(x) || !isfinite(y) || x < 1 || y < 1 || x > 8192 || y > 8192) return 5;
      if (next_token == INT64_MAX || windows.count >= 64) return 13;
      NSString *title = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
      if (!title) return 17;
      GPWindow *w = [GPWindow new];
      w.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,x,y) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
      if (!w.window) return 14;
      w.window.releasedWhenClosed = NO;
      w.window.animationBehavior = NSWindowAnimationBehaviorNone;
      w.window.contentMinSize = NSMakeSize(128,128);
      w.token = ++next_token; w.scale = w.window.backingScaleFactor;
      GPView *view = [[GPView alloc] initWithFrame:NSMakeRect(0,0,x,y)];
      view.owner=w; view.wantsLayer=YES;
      w.surface=[CAMetalLayer layer]; w.surface.device=device; w.surface.pixelFormat=MTLPixelFormatBGRA8Unorm;
      w.surface.allowsNextDrawableTimeout=YES;
#ifdef GPUI_TESTING
      w.surface.framebufferOnly=NO;
#endif
      view.layer=w.surface;
      w.window.contentView=view; w.window.delegate=w; w.window.title=title;
      windows[@(w.token)]=w; result_token=w.token;
      resize_surface(w); emit(w,1,0,0,0,0,0);
      [w.window makeFirstResponder:view];
      if (!background_host) {
        [w.window center]; [w.window makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];
      }
      return 0;
    }
    if (op == 6) {
      if (!isfinite(x) || x < 0 || x > 250) return 5;
      current=nil;
      int pump = pump_native(x);
      if (pump) return pump;
      if (events.count) { current=events[0]; [events removeObjectAtIndex:0]; }
      return 0;
    }
    if (op == 10) { emit(nil,14,0,0,0,0,0); return 0; }
    if (op == 12) {
      switch ((int)x) { case 0: [[NSCursor arrowCursor] set]; break; case 1: [[NSCursor pointingHandCursor] set]; break; case 2: [[NSCursor IBeamCursor] set]; break; default: return 9; }
      return 0;
    }
    if (op == 13) {
      current=nil;
      NSString *text = [clipboard_pasteboard() stringForType:NSPasteboardTypeString] ?: @"";
      text_result = [text dataUsingEncoding:NSUTF8StringEncoding];
      return text_result.length <= 16*1024*1024 ? 0 : 13;
    }
    if (op == 14) {
      NSString *text = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
      if (!text) return 17;
      NSPasteboard *pasteboard = clipboard_pasteboard();
      [pasteboard clearContents];
      return [pasteboard setString:text forType:NSPasteboardTypeString] ? 0 : 12;
    }
    if (op == 11) { if (state == 1) { state=2; emit(nil,15,0,0,0,0,0); } return 0; }
    GPWindow *w=windows[@(token)];
    if (!w) return op == 8 && token > 0 && token <= next_token ? 0 : 10;
    switch (op) {
      case 18:
        if (!background_host) return 9;
        [w.window orderBack:nil]; return 0;
      case 4: {
        NSString *title=[[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
        if (!title) return 17; w.window.title=title; return 0;
      }
      case 5:
        if (!isfinite(x) || !isfinite(y) || x < 1 || y < 1 || x > 8192 || y > 8192) return 5;
        [w.window setContentSize:NSMakeSize(x,y)]; return 0;
      case 7: [w.window performClose:nil]; return 0;
      case 8:
        // Keep the window live if its terminal event cannot be queued. Events
        // for this token will be removed during destruction, freeing a slot.
        if (events.count >= 4096) {
          BOOL frees_slot = NO;
          for (NSDictionary *event in events) {
            if ([event[@"token"] longLongValue] == token) { frees_slot = YES; break; }
          }
          if (!frees_slot) return 13;
        }
        destroy(w); return 0;
      case 9: return present(w,bytes,len,1,NO);
      case 16: return recover_renderer();
      case 15: resize_surface(w); current=@{@"width":@(w.window.contentView.bounds.size.width), @"height":@(w.window.contentView.bounds.size.height), @"scale":@(w.scale)}; return 0;
      case 19: {
        if (x != 0.0 && x != 1.0) return 5;
        /* A portable text-input session owns enablement while it is armed. */
        if (w.text_armed) return 12;
        GPView *view = (GPView *)w.window.contentView;
        if (x == 0.0) {
          [view unmarkText];
          w.ime_enabled = NO;
        } else {
          w.ime_enabled = YES;
          [w.window makeFirstResponder:view];
        }
        return 0;
      }
      case 20: {
        if (!isfinite(x) || !isfinite(y) || len != 8 || !bytes) return 5;
        uint32_t width = (uint32_t)bytes[0] | ((uint32_t)bytes[1] << 8) |
                         ((uint32_t)bytes[2] << 16) | ((uint32_t)bytes[3] << 24);
        uint32_t height = (uint32_t)bytes[4] | ((uint32_t)bytes[5] << 8) |
                          ((uint32_t)bytes[6] << 16) | ((uint32_t)bytes[7] << 24);
        if (x < -8192.0 || y < -8192.0 || x > 8192.0 || y > 8192.0 ||
            width == 0 || height == 0 || width > 8192 || height > 8192)
          return 5;
        w.ime_caret = NSMakeRect(x, y, (double)width, (double)height);
        return 0;
      }
      case 21: {
        if (x != 0.0 && x != 1.0) return 5;
        if (!w.ime_enabled) return 9;
        GPView *view = (GPView *)w.window.contentView;
        if (x != 0.0 && view.marked && view.marked_text.length > 0) {
          [view insertText:view.marked_text replacementRange:view.marked_range];
        } else {
          [view unmarkText];
        }
        return 0;
      }
      default: return 9;
    }
  }
}
static int64_t native_integer(int32_t field) {
  if (![NSThread isMainThread]) return 0;
  if (field >= 100) { NSData *text = current[@"text"] ?: text_result; return field-100 < (int)text.length ? ((const uint8_t *)text.bytes)[field-100] : 0; }
  switch(field) {
    case 0:return result_token; case 1:return [current[@"kind"] longLongValue];
    case 2:return [current[@"token"] longLongValue]; case 3:return [current[@"seq"] longLongValue];
    case 4:return [current[@"mods"] longLongValue]; case 5:return [current[@"code"] longLongValue];
    case 6:return [current[@"repeat"] longLongValue]; case 7:return 1;
    case 8:return [(current[@"text"] ?: text_result) length]; case 9:return host_epoch;
    default:return 0;
  }
}
enum { MACOS_DISPLAY_CAPACITY = 16, MACOS_DISPLAY_FIELDS = 14 };
static BOOL valid_screen_rect(NSRect rect) {
  return isfinite(NSMinX(rect)) && isfinite(NSMinY(rect)) &&
      isfinite(NSWidth(rect)) && isfinite(NSHeight(rect)) &&
      NSWidth(rect) > 0 && NSHeight(rect) > 0;
}
static BOOL screen_display_id(NSScreen *screen, CGDirectDisplayID *display) {
  id value = screen.deviceDescription[@"NSScreenNumber"];
  if (![value isKindOfClass:NSNumber.class]) return NO;
  double number = [value doubleValue];
  if (!isfinite(number) || number < 0 || number > UINT32_MAX ||
      floor(number) != number) return NO;
  *display = (CGDirectDisplayID)number;
  return YES;
}
static NSWindow *host_key_window(void) {
  NSWindow *key = NSApp.keyWindow;
  if (!key) return nil;
  for (GPWindow *window in windows.allValues)
    if (!window.closing && window.window == key) return key;
  return nil;
}
int32_t gpui_macos_display_snapshot_v1(int64_t host, double *records,
                                      int32_t capacity) {
  if (![NSThread isMainThread]) return -18;
  if (!records || capacity != MACOS_DISPLAY_CAPACITY * MACOS_DISPLAY_FIELDS)
    return -5;
  if (!state) return -1;
  if (state == 2) return -19;
  if (host != host_epoch) return -10;
  @autoreleasepool {
    NSArray<NSScreen *> *screens = NSScreen.screens;
    if (![screens isKindOfClass:NSArray.class]) return -20;
    NSUInteger count = screens.count;
    if (count > MACOS_DISPLAY_CAPACITY) return -13;
    double copied[MACOS_DISPLAY_CAPACITY * MACOS_DISPLAY_FIELDS] = {0};
    CGDirectDisplayID identifiers[MACOS_DISPLAY_CAPACITY] = {0};
    NSWindow *key_window = host_key_window();
    NSScreen *key_screen = key_window.screen;
    CGDirectDisplayID key_display = 0;
    if (key_screen && !screen_display_id(key_screen, &key_display))
      return -17;
    for (NSUInteger index = 0; index < count; index++) {
      NSScreen *screen = screens[index];
      if (![screen isKindOfClass:NSScreen.class]) return -20;
      CGDirectDisplayID display = 0;
      if (!screen_display_id(screen, &display)) return -17;
      if (!CGDisplayIsOnline(display)) return -12;
      NSRect frame = screen.frame;
      NSRect visible = screen.visibleFrame;
      double scale = screen.backingScaleFactor;
      if (!valid_screen_rect(frame) || !valid_screen_rect(visible) ||
          !isfinite(scale) || scale <= 0 || scale > 8) return -20;
      CGDisplayModeRef mode = CGDisplayCopyDisplayMode(display);
      if (!mode) return CGDisplayIsOnline(display) ? -20 : -12;
      size_t mode_width = CGDisplayModeGetPixelWidth(mode);
      size_t mode_height = CGDisplayModeGetPixelHeight(mode);
      double refresh = CGDisplayModeGetRefreshRate(mode);
      CGDisplayModeRelease(mode);
      if (!mode_width || !mode_height || mode_width > INT32_MAX ||
          mode_height > INT32_MAX || !isfinite(refresh) || refresh < 0 ||
          refresh > 1000) return -20;
      int base = (int)index * MACOS_DISPLAY_FIELDS;
      copied[base] = NSMinX(frame);
      copied[base + 1] = NSMinY(frame);
      copied[base + 2] = NSWidth(frame);
      copied[base + 3] = NSHeight(frame);
      copied[base + 4] = NSMinX(visible);
      copied[base + 5] = NSMinY(visible);
      copied[base + 6] = NSWidth(visible);
      copied[base + 7] = NSHeight(visible);
      copied[base + 8] = scale;
      copied[base + 9] = (double)mode_width;
      copied[base + 10] = (double)mode_height;
      copied[base + 11] = refresh;
      copied[base + 12] = CGDisplayIsMain(display) ? 1 : 0;
      copied[base + 13] = key_screen && display == key_display ? 1 : 0;
      identifiers[index] = display;
      if (!CGDisplayIsOnline(display)) return -12;
    }
    NSArray<NSScreen *> *current_screens = NSScreen.screens;
    if (![current_screens isKindOfClass:NSArray.class] ||
        current_screens.count != count) return -12;
    for (NSUInteger index = 0; index < count; index++) {
      CGDirectDisplayID current_display = 0;
      if (!screen_display_id(current_screens[index], &current_display))
        return -12;
      if (current_display != identifiers[index] ||
          !CGDisplayIsOnline(current_display)) return -12;
    }
    if (count) memcpy(records, copied, count * MACOS_DISPLAY_FIELDS * sizeof(double));
    return (int32_t)count;
  }
}
static double native_number(int32_t field) {
  if (![NSThread isMainThread]) return 0;
  NSArray *keys=@[@"scale",@"x",@"y",@"width",@"height"];
  return field >= 0 && field < 5 ? [current[keys[field]] doubleValue] : 0;
}
const GpuiApi *gpui_macos_api_v1(void) {
  static const GpuiApi api={1,sizeof(GpuiApi),native_call,native_integer,native_number};
  return &api;
}

/* Portable text-input transport. A session owns enablement, epoch, and the
 * ordered record stream; the ordinary event queue keeps non-composition
 * records. Epochs are host-issued and never reused. */
static BOOL text_epoch_current(GPWindow *w, int64_t epoch) {
  return w && w.text_armed && epoch == w.text_epoch;
}
static BOOL event_fences_text(NSDictionary *e, int64_t token,
                              int64_t armed_seq, int64_t record_win_seq) {
  if ([e[@"token"] longLongValue] != token) return NO;
  int64_t seq = [e[@"seq"] longLongValue];
  if (seq <= armed_seq || seq >= record_win_seq) return NO;
  switch ([e[@"kind"] intValue]) {
    case 6:  // FocusChanged(false)
    case 8:  // PointerButtonPressed
    case 10: // KeyPressed
    case 12: // CloseRequested
    case 13: // Destroyed
    case 16: // Scroll
    case 18: // PointerButtonMultiClick
      return YES;
    case 7:  // PointerMoved (fence only on active drag, not passive hover)
      return [e[@"drag"] intValue] != 0;
    default:
      return NO;
  }
}
static void drop_text_mirror_sequence(GPWindow *w, int64_t text_seq) {
  if (!w || text_seq <= 0) return;
  int64_t token = w.token;
  int64_t epoch = w.text_epoch;
  NSIndexSet *mirror_indices = [events indexesOfObjectsPassingTest:^BOOL(NSDictionary *e, NSUInteger i, BOOL *stop) {
    (void)i; (void)stop;
    return [e[@"kind"] intValue] == 20 &&
           [e[@"token"] longLongValue] == token &&
           [e[@"epoch"] longLongValue] == epoch &&
           (int64_t)[e[@"height"] doubleValue] == text_seq;
  }];
  [events removeObjectsAtIndexes:mirror_indices];
}
static void drop_text_events(GPWindow *w, BOOL other_epochs_only) {
  if (!w) return;
  int64_t token = w.token;
  int64_t epoch = w.text_epoch;
  NSIndexSet *indices = [text_events indexesOfObjectsPassingTest:^BOOL(NSDictionary *e, NSUInteger i, BOOL *stop) {
    (void)i; (void)stop;
    if ([e[@"token"] longLongValue] != token) return NO;
    return !other_epochs_only || [e[@"epoch"] longLongValue] != epoch;
  }];
  [text_events removeObjectsAtIndexes:indices];
  NSIndexSet *mirror_indices = [events indexesOfObjectsPassingTest:^BOOL(NSDictionary *e, NSUInteger i, BOOL *stop) {
    (void)i; (void)stop;
    if ([e[@"kind"] intValue] != 20 || [e[@"token"] longLongValue] != token) return NO;
    return !other_epochs_only || [e[@"epoch"] longLongValue] != epoch;
  }];
  [events removeObjectsAtIndexes:mirror_indices];
}
int32_t gpui_macos_text_available_v1(void) { return 1; }
int32_t gpui_macos_text_session_v1(int32_t op, int64_t token, int64_t epoch,
                                   double *fields, const uint8_t *bytes,
                                   int32_t length) {
  if (![NSThread isMainThread]) return 18;
  if (length < 0 || (length > 0 && !bytes)) return 5;
  @autoreleasepool {
    if (!state) return 1;
    GPWindow *w = windows[@(token)];
    if (!w || w.closing) return 14;
    GPView *view = (GPView *)w.window.contentView;
    switch (op) {
      case 1: {
        if (w.text_armed) return 12;
        if (next_text_epoch == INT64_MAX) return 13;
        w.text_armed = YES;
        w.text_epoch = ++next_text_epoch;
        w.text_sequence = 0;
        [view resetImeState];
        w.ime_enabled = YES;
        [w.window makeFirstResponder:view];
        drop_text_events(w, NO);
        w.text_armed_sequence = w.sequence;
        if (fields) fields[0] = (double)w.text_epoch;
        return 0;
      }
      case 2: {
        if (!text_epoch_current(w, epoch)) return 10;
        if (!fields) return 5;
        double x = fields[0], y = fields[1], width = fields[2], height = fields[3];
        if (!isfinite(x) || !isfinite(y) || !isfinite(width) || !isfinite(height))
          return 5;
        if (x < -8192.0 || y < -8192.0 || x > 8192.0 || y > 8192.0 ||
            width <= 0.0 || height <= 0.0 || width > 8192.0 || height > 8192.0)
          return 5;
        w.ime_caret = NSMakeRect(x, y, width, height);
        return 0;
      }
      case 3: {
        if (!text_epoch_current(w, epoch)) return 10;
        if (next_text_epoch == INT64_MAX) return 13;
        [view resetImeState];
        w.text_epoch = ++next_text_epoch;
        /* Records from the replaced epoch must not arrive after cancellation. */
        drop_text_events(w, YES);
        if (fields) fields[0] = (double)w.text_epoch;
        return 0;
      }
      case 4: {
        if (!text_epoch_current(w, epoch)) return 10;
        [view resetImeState];
        w.ime_enabled = NO;
        w.text_armed = NO;
        w.text_epoch = 0;
        w.text_armed_sequence = 0;
        drop_text_events(w, NO);
        return 0;
      }
      default: return 5;
    }
  }
}
int32_t gpui_macos_text_next_v1(int64_t token, int64_t epoch, int32_t timeout_ms,
                                double *fields, uint8_t *payload,
                                int32_t capacity) {
  if (![NSThread isMainThread]) return 18;
  if (!fields || !payload || capacity < 0 || capacity > 16*1024*1024) return 5;
  if (timeout_ms < 0 || timeout_ms > 250) return 5;
  @autoreleasepool {
    if (!state) return 1;
    GPWindow *w = windows[@(token)];
    if (!w || w.closing) return 14;
    if (!text_epoch_current(w, epoch)) return 10;
    fields[0] = 0.0;
    NSInteger index = -1;
    BOOL fenced = NO;
    for (NSInteger attempt = 0; attempt < 2 && index < 0 && !fenced; attempt++) {
      for (NSUInteger i = 0; i < text_events.count; i++) {
        NSDictionary *record = text_events[i];
        if ([record[@"token"] longLongValue] == token &&
            [record[@"epoch"] longLongValue] == epoch) {
          int64_t record_win_seq = [record[@"win_seq"] longLongValue];
          for (NSDictionary *e in events) {
            if (event_fences_text(e, token, w.text_armed_sequence,
                                  record_win_seq)) {
              fenced = YES;
              break;
            }
          }
          if (!fenced) {
            index = (NSInteger)i;
          }
          break;
        }
      }
      if (index < 0 && !fenced && attempt == 0 && timeout_ms > 0) {
        BOOL has_pending_fence = NO;
        for (NSDictionary *e in events) {
          if (event_fences_text(e, token, w.text_armed_sequence, INT64_MAX)) {
            has_pending_fence = YES;
            break;
          }
        }
        if (has_pending_fence) break;
        NSDate *until = [NSDate dateWithTimeIntervalSinceNow:timeout_ms/1000.0];
        NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:until inMode:NSDefaultRunLoopMode dequeue:YES];
        if (event) [NSApp sendEvent:event];
        [NSApp updateWindows];
      }
    }
    if (text_overflow) { text_overflow = NO; return 13; }
    if (index < 0) return 0;
    NSDictionary *record = text_events[(NSUInteger)index];
    NSData *text = record[@"text"] ?: [NSData data];
    if (text.length > (NSUInteger)capacity) return 13;
    [text_events removeObjectAtIndex:(NSUInteger)index];
    drop_text_mirror_sequence(w, [record[@"seq"] longLongValue]);
    fields[0] = 1.0;
    fields[1] = [record[@"kind"] doubleValue];
    fields[2] = [record[@"seq"] doubleValue];
    fields[3] = [record[@"epoch"] doubleValue];
    fields[4] = [record[@"cursor"] doubleValue];
    fields[5] = (double)text.length;
    if (text.length) memcpy(payload, text.bytes, text.length);
    return 0;
  }
}

/* Opt-in E2E access to the last completed native Metal frame. Pixel copying
 * canonicalizes the private BGRA drawable bytes to top-left RGBA8. */
int32_t gpui_macos_test_frame_meta_v1(int64_t window, double *output) {
#ifdef GPUI_TESTING
  if (![NSThread isMainThread]) return 18;
  const char *enabled = getenv("GPUI_NATIVE_E2E");
  if (!enabled || strcmp(enabled, "1") != 0) return 9;
  if (!output) return 5;
  GPWindow *target = windows[@(window)];
  if (!target || !target.window) return 10;
  if (!frame_pixels || frame_window_token != window) return 12;
  if (!frame_width || !frame_height || frame_width > 16384 || frame_height > 16384 ||
      frame_width * frame_height > 16 * 1024 * 1024 || frame_stride < frame_width * 4 ||
      frame_pixels.length < frame_stride * frame_height) return 13;
  output[0] = (double)frame_width;
  output[1] = (double)frame_height;
  output[2] = frame_scale;
  return 0;
#else
  (void)window; (void)output;
  return 9;
#endif
}

int32_t gpui_macos_test_frame_copy_v1(int64_t window, uint8_t *output,
                                      int32_t capacity) {
#ifdef GPUI_TESTING
  if (![NSThread isMainThread]) return 18;
  const char *enabled = getenv("GPUI_NATIVE_E2E");
  if (!enabled || strcmp(enabled, "1") != 0) return 9;
  GPWindow *target = windows[@(window)];
  if (!target || !target.window) return 10;
  if (!frame_pixels || frame_window_token != window) return 12;
  NSUInteger pixels = frame_width * frame_height;
  if (!frame_width || !frame_height || frame_width > 16384 || frame_height > 16384 ||
      pixels > 16 * 1024 * 1024 || frame_stride < frame_width * 4 ||
      frame_pixels.length < frame_stride * frame_height || pixels * 4 > INT32_MAX) return 13;
  NSUInteger required = pixels * 4;
  if (!output || capacity < 0 || (NSUInteger)capacity != required) return 5;
  const uint8_t *source = frame_pixels.bytes;
  for (NSUInteger y = 0; y < frame_height; ++y) {
    for (NSUInteger x = 0; x < frame_width; ++x) {
      NSUInteger src = y * frame_stride + x * 4;
      NSUInteger dst = (y * frame_width + x) * 4;
      output[dst] = source[src + 2];
      output[dst + 1] = source[src + 1];
      output[dst + 2] = source[src];
      output[dst + 3] = source[src + 3];
    }
  }
  return 0;
#else
  (void)window; (void)output; (void)capacity;
  return 9;
#endif
}

/* Opt-in, window-scoped E2E events. They travel through NSWindow's normal
 * dispatch path and cannot target arbitrary desktop windows. */
int32_t gpui_macos_test_post_click_v1(int64_t token, double x, double y) {
#ifdef GPUI_TESTING
  if (![NSThread isMainThread]) return 18;
  const char *enabled = getenv("GPUI_NATIVE_E2E");
  if (!enabled || strcmp(enabled, "1") != 0) return 9;
  GPWindow *target = windows[@(token)];
  if (!target || !target.window || target.closing) return 10;
  NSView *content = target.window.contentView;
  if (!isfinite(x) || !isfinite(y) || x < 0 || y < 0 ||
      x >= content.bounds.size.width || y >= content.bounds.size.height)
    return 5;
  NSPoint location = [content convertPoint:NSMakePoint(x, y) toView:nil];
  NSTimeInterval timestamp = NSProcessInfo.processInfo.systemUptime;
  NSEvent *down = [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown
      location:location modifierFlags:0 timestamp:timestamp
      windowNumber:target.window.windowNumber context:nil eventNumber:1
      clickCount:1 pressure:1.0];
  NSEvent *up = [NSEvent mouseEventWithType:NSEventTypeLeftMouseUp
      location:location modifierFlags:0 timestamp:timestamp + 0.001
      windowNumber:target.window.windowNumber context:nil eventNumber:1
      clickCount:1 pressure:0.0];
  if (!down || !up) return 16;
  [target.window sendEvent:down];
  [target.window sendEvent:up];
  return 0;
#else
  (void)token; (void)x; (void)y;
  return 9;
#endif
}

int32_t gpui_macos_test_post_click_count_v1(int64_t token, double x, double y,
                                            int32_t click_count) {
#ifdef GPUI_TESTING
  if (![NSThread isMainThread]) return 18;
  const char *enabled = getenv("GPUI_NATIVE_E2E");
  if (!enabled || strcmp(enabled, "1") != 0) return 9;
  if (click_count < 1 || click_count > 3) return 5;
  GPWindow *target = windows[@(token)];
  if (!target || !target.window || target.closing) return 10;
  NSView *content = target.window.contentView;
  if (!isfinite(x) || !isfinite(y) || x < 0 || y < 0 ||
      x >= content.bounds.size.width || y >= content.bounds.size.height)
    return 5;
  NSPoint location = [content convertPoint:NSMakePoint(x, y) toView:nil];
  NSTimeInterval timestamp = NSProcessInfo.processInfo.systemUptime;
  NSEvent *down = [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown
      location:location modifierFlags:0 timestamp:timestamp
      windowNumber:target.window.windowNumber context:nil eventNumber:1
      clickCount:(NSInteger)click_count pressure:1.0];
  NSEvent *up = [NSEvent mouseEventWithType:NSEventTypeLeftMouseUp
      location:location modifierFlags:0 timestamp:timestamp + 0.001
      windowNumber:target.window.windowNumber context:nil eventNumber:1
      clickCount:(NSInteger)click_count pressure:0.0];
  if (!down || !up) return 16;
  [target.window sendEvent:down];
  [target.window sendEvent:up];
  return 0;
#else
  (void)token; (void)x; (void)y; (void)click_count;
  return 9;
#endif
}

#ifdef GPUI_TESTING
static int32_t post_synthetic_key_event(int64_t token, BOOL send_down,
                                        BOOL send_up, int32_t is_repeat,
                                        int32_t key_code,
                                        int32_t modifier_bits,
                                        const uint8_t *bytes, int32_t length) {
  if (![NSThread isMainThread]) return 18;
  const char *enabled = getenv("GPUI_NATIVE_E2E");
  if (!enabled || strcmp(enabled, "1") != 0) return 9;
  if (key_code < 0 || key_code > 127 || modifier_bits < 0 ||
      (modifier_bits & ~15) != 0) return 5;
  if (is_repeat != 0 && is_repeat != 1) return 5;
  if (is_repeat && !send_down) return 5;
  if (length < 0 || (length > 0 && !bytes) || length > 256) return 5;
  GPWindow *target = windows[@(token)];
  if (!target || !target.window || target.closing) return 10;
  NSString *characters = [[NSString alloc] initWithBytes:bytes
      length:(NSUInteger)length encoding:NSUTF8StringEncoding];
  if (!characters) return 17;
  NSUInteger flags = 0;
  if (modifier_bits & 1) flags |= NSEventModifierFlagShift;
  if (modifier_bits & 2) flags |= NSEventModifierFlagControl;
  if (modifier_bits & 4) flags |= NSEventModifierFlagOption;
  if (modifier_bits & 8) flags |= NSEventModifierFlagCommand;
  NSTimeInterval timestamp = NSProcessInfo.processInfo.systemUptime;
  if (send_down) {
    NSEvent *down = [NSEvent keyEventWithType:NSEventTypeKeyDown
        location:NSZeroPoint modifierFlags:flags timestamp:timestamp
        windowNumber:target.window.windowNumber context:nil characters:characters
        charactersIgnoringModifiers:characters isARepeat:(is_repeat != 0)
        keyCode:(unsigned short)key_code];
    if (!down) return 16;
    [target.window sendEvent:down];
  }
  if (send_up) {
    NSEvent *up = [NSEvent keyEventWithType:NSEventTypeKeyUp
        location:NSZeroPoint modifierFlags:flags timestamp:timestamp + 0.001
        windowNumber:target.window.windowNumber context:nil characters:characters
        charactersIgnoringModifiers:characters isARepeat:NO
        keyCode:(unsigned short)key_code];
    if (!up) return 16;
    [target.window sendEvent:up];
  }
  return 0;
}
#endif

int32_t gpui_macos_test_post_key_v1(int64_t token, int32_t key_code,
                                    int32_t modifier_bits,
                                    const uint8_t *bytes, int32_t length) {
#ifdef GPUI_TESTING
  return post_synthetic_key_event(token, YES, YES, 0, key_code, modifier_bits,
                                  bytes, length);
#else
  (void)token; (void)key_code; (void)modifier_bits; (void)bytes; (void)length;
  return 9;
#endif
}

int32_t gpui_macos_test_post_key_event_v1(int64_t token, int32_t is_key_up,
                                          int32_t is_repeat, int32_t key_code,
                                          int32_t modifier_bits,
                                          const uint8_t *bytes,
                                          int32_t length) {
#ifdef GPUI_TESTING
  if (is_key_up != 0 && is_key_up != 1) return 5;
  return post_synthetic_key_event(token, is_key_up == 0, is_key_up != 0,
                                  is_repeat, key_code, modifier_bits, bytes,
                                  length);
#else
  (void)token; (void)is_key_up; (void)is_repeat; (void)key_code;
  (void)modifier_bits; (void)bytes; (void)length;
  return 9;
#endif
}

int32_t gpui_macos_text_caret_screen_v1(int64_t token, double *output) {
  if (![NSThread isMainThread]) return 18;
  const char *enabled = getenv("GPUI_NATIVE_E2E");
  if (!enabled || strcmp(enabled, "1") != 0) return 9;
  if (!output) return 5;
  GPWindow *target = windows[@(token)];
  if (!target || !target.window || target.closing) return 10;
  NSRect caret = target.ime_caret;
  if (!isfinite(NSMinX(caret)) || !isfinite(NSMinY(caret)) ||
      !isfinite(NSWidth(caret)) || !isfinite(NSHeight(caret)) ||
      NSWidth(caret) <= 0 || NSHeight(caret) <= 0)
    caret = NSMakeRect(0, 0, 1, 18);
  NSRect in_window = [target.window.contentView convertRect:caret toView:nil];
  NSRect screen = [target.window convertRectToScreen:in_window];
  output[0] = screen.origin.x;
  output[1] = screen.origin.y;
  output[2] = screen.size.width;
  output[3] = screen.size.height;
  return 0;
}

int32_t gpui_macos_test_post_composition_v1(int64_t token, int32_t kind,
                                            int32_t cursor,
                                            const uint8_t *bytes,
                                            int32_t length) {
#ifdef GPUI_TESTING
  if (![NSThread isMainThread]) return 18;
  const char *enabled = getenv("GPUI_NATIVE_E2E");
  if (!enabled || strcmp(enabled, "1") != 0) return 9;
  if (kind < 0 || kind > 3 || cursor < 0 || cursor > 16384) return 5;
  if (length < 0 || (length > 0 && !bytes) || length > 65536) return 5;
  GPWindow *target = windows[@(token)];
  if (!target || !target.window || target.closing) return 10;
  if (!target.ime_enabled) return 9;
  GPView *view = (GPView *)target.window.contentView;
  NSString *text = [[NSString alloc] initWithBytes:bytes
      length:(NSUInteger)length encoding:NSUTF8StringEncoding];
  if (!text) return 17;
  switch (kind) {
    case 0:
      [view resetImeState];
      break;
    case 1:
      [view setMarkedText:text
          selectedRange:NSMakeRange((NSUInteger)cursor, 0)
          replacementRange:NSMakeRange(NSNotFound, 0)];
      break;
    case 2:
      [view insertText:text replacementRange:NSMakeRange(NSNotFound, 0)];
      break;
    case 3:
      [view unmarkText];
      break;
  }
  return 0;
#else
  (void)token; (void)kind; (void)cursor; (void)bytes; (void)length;
  return 9;
#endif
}

int32_t gpui_macos_test_post_escape_v1(int64_t token) {
#ifdef GPUI_TESTING
  if (![NSThread isMainThread]) return 18;
  const char *enabled = getenv("GPUI_NATIVE_E2E");
  if (!enabled || strcmp(enabled, "1") != 0) return 9;
  GPWindow *target = windows[@(token)];
  if (!target || !target.window || target.closing) return 10;
  NSTimeInterval timestamp = NSProcessInfo.processInfo.systemUptime;
  NSEvent *down = [NSEvent keyEventWithType:NSEventTypeKeyDown
      location:NSZeroPoint modifierFlags:0 timestamp:timestamp
      windowNumber:target.window.windowNumber context:nil characters:@"\e"
      charactersIgnoringModifiers:@"\e" isARepeat:NO keyCode:53];
  NSEvent *up = [NSEvent keyEventWithType:NSEventTypeKeyUp
      location:NSZeroPoint modifierFlags:0 timestamp:timestamp + 0.001
      windowNumber:target.window.windowNumber context:nil characters:@"\e"
      charactersIgnoringModifiers:@"\e" isARepeat:NO keyCode:53];
  if (!down || !up) return 16;
  [target.window sendEvent:down];
  [target.window sendEvent:up];
  return 0;
#else
  (void)token;
  return 9;
#endif
}


static int check_scene_host(int64_t host) {
  if (![NSThread isMainThread]) return 18;
  if (state == 2) return 19;
  if (!state) return 1;
  return host == host_epoch ? 0 : 10;
}

int32_t gpui_macos_upload_image_v1(int64_t host, int64_t resource, int32_t index,
    int32_t width, int32_t height, const uint8_t *bytes, int32_t length) {
  int error=check_scene_host(host);
  if (error) return error;
  if (index < 0 || index >= 256 || width < 1 || width > 16384 ||
      height < 1 || height > 16384 || !bytes) return 5;
  uint64_t size=(uint64_t)width*height*4;
  if (size > max_frame_bytes) return 13;
  if (size != (uint64_t)length) return 5;
  @autoreleasepool {
    NSNumber *key=@((uint64_t)resource), *frame_key=@(index);
    NSMutableDictionary *frames=image_frames[key];
    GPImageFrame *previous=frames[frame_key];
    NSUInteger base=image_bytes-previous.pixels.length;
    if (size > max_frame_bytes-base || (!previous && image_count >= 1024)) return 13;
    NSData *pixels=[NSData dataWithBytes:bytes length:(NSUInteger)size];
    if (!pixels) return 13;
    if (!frames) image_frames[key]=frames=[NSMutableDictionary new];
    GPImageFrame *frame=[GPImageFrame new];
    frame.pixels=pixels; frame.width=(NSUInteger)width; frame.height=(NSUInteger)height;
    frames[frame_key]=frame; image_bytes=base+(NSUInteger)size;
    if (!previous) image_count++;
    return 0;
  }
}

int32_t gpui_macos_release_image_v1(int64_t host, int64_t resource) {
  int error=check_scene_host(host);
  if (error) return error;
  @autoreleasepool {
    NSNumber *key=@((uint64_t)resource);
    NSDictionary *frames=image_frames[key];
    for (GPImageFrame *frame in frames.allValues) image_bytes-=frame.pixels.length;
    image_count-=frames.count;
    [image_frames removeObjectForKey:key];
    return 0;
  }
}

int32_t gpui_macos_present_scene_v1(int64_t host, int64_t window, int32_t abi,
    int32_t capture, const uint8_t *bytes, int32_t length) {
  int error=check_scene_host(host);
  if (error) return error;
  if (abi < 4 || abi > 6 || (capture != 0 && capture != 1) || (capture && abi != 6)) return 9;
  if (!bytes || length <= 0 || length > 16*1024*1024) return 5;
  @autoreleasepool {
    if (capture) clear_capture();
    GPWindow *target=windows[@(window)];
    if (!target || !target.window || target.closing) return 10;
    return present(target,bytes,length,abi,capture != 0);
  }
}

int32_t gpui_macos_capture_metrics_v1(int64_t host, int64_t window, int32_t *output) {
  int error=check_scene_host(host);
  if (error) return error;
  if (!output) return 5;
  if (!captured_bgra || captured_window != window) return 10;
  output[0]=(int32_t)captured_width; output[1]=(int32_t)captured_height;
  return 0;
}

int32_t gpui_macos_capture_copy_v1(int64_t host, int64_t window, uint8_t *output, int32_t capacity) {
  int error=check_scene_host(host);
  if (error) return error;
  if (!captured_bgra || captured_window != window) return 10;
  if (!output || capacity < 0 || (NSUInteger)capacity != captured_width*captured_height*4) return 5;
  const uint8_t *source=captured_bgra.bytes;
  for (NSUInteger y=0; y<captured_height; ++y) {
    for (NSUInteger x=0; x<captured_width; ++x) {
      size_t src=y*captured_stride+x*4, dst=(y*captured_width+x)*4;
      output[dst]=source[src+2]; output[dst+1]=source[src+1];
      output[dst+2]=source[src]; output[dst+3]=source[src+3];
    }
  }
  clear_capture();
  return 0;
}
