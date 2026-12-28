/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMScreenView.h"
#import "IMArt.h"
#import "IMCRT.h"
#import "IMKeyMap.h"
#import "IMPreferences.h"
#import "IMSceneView.h"

NSString *const IMScreenFocused = @"IMScreenFocused";

/* AltoKey's MouseButton. */
enum { IMRed = 0, IMBlue = 1, IMYellow = 2 };

/* The keys X reports for the two Shift keys, to tell them apart. */
enum { IMLeftShiftCode = 50, IMRightShiftCode = 62 };

@implementation IMScreenView
{
  IMEmulation *emulation;
  NSBitmapImageRep *bitmap;       /* as the Alto made it */
  NSBitmapImageRep *tube;         /* as the tube shows it, or nil */
  NSMutableData *glow;            /* what the phosphor still gives off */
  NSMutableData *seen;            /* the Alto's last picture */
  NSMutableData *shown;           /* what was last asked to be drawn */
  BOOL fading;
  NSMutableDictionary *pressed;   /* key code -> IMKey */
  NSMutableDictionary *shifts;    /* key code -> the Shift its character needs */
  NSNumber *wanted;               /* of the character last typed and held */
  BOOL sentLeft, sentRight;       /* the Alto's Shift keys */
  int buttons[3];                 /* host button -> Alto button */
  BOOL leftShift, rightShift, control, hidden;
  NSTrackingRectTag tracking;
  BOOL wasOff;
  NSTimeInterval switched;
}

@synthesize machine = _machine;

- (instancetype) initWithEmulation: (IMEmulation *)e machine: (NSUInteger)m
{
  if ((self = [super initWithFrame:
                 NSMakeRect(0, 0, IM_ALTO_WIDTH, IM_ALTO_HEIGHT)]) != nil)
    {
      emulation = e;
      _machine = m;
      pressed = [NSMutableDictionary dictionary];
      shifts = [NSMutableDictionary dictionary];
      bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes: NULL
        pixelsWide: IM_ALTO_WIDTH pixelsHigh: IM_ALTO_HEIGHT
        bitsPerSample: 8 samplesPerPixel: 4 hasAlpha: YES isPlanar: NO
        colorSpaceName: NSCalibratedRGBColorSpace
        bytesPerRow: IM_ALTO_WIDTH * 4 bitsPerPixel: 32];
    }
  return self;
}

- (BOOL) isFlipped
{
  return YES;
}

/* A dark tube shows the glass of the picture behind. */
- (BOOL) isDark
{
  return wasOff && [self sinceSwitched] >= 1;
}

- (BOOL) isOpaque
{
  return ![self isDark];
}

- (BOOL) acceptsFirstResponder
{
  return YES;
}

- (BOOL) acceptsFirstMouse: (NSEvent *)event
{
  return YES;
}

- (BOOL) becomeFirstResponder
{
  [emulation focusMachine: _machine];
  [[NSNotificationCenter defaultCenter]
    postNotificationName: IMScreenFocused object: self];
  return YES;
}

- (BOOL) resignFirstResponder
{
  [self forget];
  return YES;
}

/* Releases whatever is held. */
- (void) forget
{
  [pressed removeAllObjects];
  [shifts removeAllObjects];
  wanted = nil;
  sentLeft = sentRight = NO;
  leftShift = rightShift = control = NO;
  [emulation releaseAll];
}

- (NSBitmapImageRep *) screenImage
{
  return bitmap;
}

- (void) refresh
{
  BOOL off = [emulation isOff: _machine];

  if (off != wasOff)
    {
      wasOff = off;
      switched = [NSDate timeIntervalSinceReferenceDate];
    }
  BOOL changed = [emulation copyScreenOfMachine: _machine into: [bitmap bitmapData]];
  BOOL crt = [[NSUserDefaults standardUserDefaults] boolForKey: IMPrefCRT];
  int first, count;

  /* The Alto makes a frame sixty times a second, mostly the same one. */
  if (changed)
    {
      if (seen == nil)
        {
          seen = [NSMutableData dataWithLength: IM_ALTO_WIDTH * IM_ALTO_HEIGHT * 4];
        }
      if (IMShowsLife([bitmap bitmapData], [seen bytes],
                          IM_ALTO_WIDTH, IM_ALTO_HEIGHT))
        {
          [emulation stir];
        }
      changed = IMChangedRows([bitmap bitmapData], [seen mutableBytes],
                              IM_ALTO_WIDTH, IM_ALTO_HEIGHT, &first, &count);
    }
  if (crt != (tube != nil))
    {
      changed = YES;
      tube = nil;
    }
  if (crt && (changed || fading || tube == nil
              || ([tube pixelsHigh] > IM_ALTO_HEIGHT) != [self hasRoomForLines]))
    {
      [self shine];
    }
  NSBitmapImageRep *now = tube ?: bitmap;
  int rows = (int)[now pixelsHigh];
  NSUInteger length = (NSUInteger)IM_ALTO_WIDTH * 4 * rows;
  BOOL whole = [self sinceSwitched] < 1.3;

  if ([shown length] != length)
    {
      shown = [NSMutableData dataWithLength: length];
      whole = YES;
    }
  if (IMChangedRows([now bitmapData], [shown mutableBytes], IM_ALTO_WIDTH, rows,
                    &first, &count) && !whole)
    {
      NSRect screen = NSIsEmptyRect(_moving) ? [self screenRect] : _moving;
      CGFloat line = screen.size.height / rows;

      /* With the neighbors the filter reads from. */
      [self setNeedsDisplayInRect: NSIntegralRect(NSMakeRect(screen.origin.x,
        screen.origin.y + (first - 2) * line, screen.size.width, (count + 4) * line))];
    }
  if (whole)
    {
      [self setNeedsDisplay: YES];
    }
}

/* Two points to a line of the Alto, and there is room for the gap. */
- (BOOL) hasRoomForLines
{
  return [self screenRect].size.height >= 1.9 * IM_ALTO_HEIGHT;
}

/* Draws the Alto's picture as the tube shows it, with scan lines where the
   view has points enough for them. */
- (void) shine
{
  BOOL lines = [self hasRoomForLines];
  NSInteger rows = (lines ? 2 : 1) * IM_ALTO_HEIGHT;

  if (tube == nil || [tube pixelsHigh] != rows)
    {
      tube = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes: NULL
        pixelsWide: IM_ALTO_WIDTH pixelsHigh: rows
        bitsPerSample: 8 samplesPerPixel: 4 hasAlpha: YES isPlanar: NO
        colorSpaceName: NSCalibratedRGBColorSpace
        bytesPerRow: IM_ALTO_WIDTH * 4 bitsPerPixel: 32];
    }
  if (glow == nil)
    {
      glow = [NSMutableData dataWithLength: IM_ALTO_WIDTH * IM_ALTO_HEIGHT];
    }
  fading = IMCRTFrame([bitmap bitmapData], [glow mutableBytes], [tube bitmapData],
                      IM_ALTO_WIDTH, IM_ALTO_HEIGHT, lines);
}

/* From 0 at the power switch to 1 when the tube has settled. */
- (double) sinceSwitched
{
  return ([NSDate timeIntervalSinceReferenceDate] - switched) / 0.7;
}

/* The tube: it opens from a bright line when powered, and falls back to one. */
- (void) drawTube: (NSRect)screen
{
  double t = [self sinceSwitched];

  if (t < 1)
    {
      double open = wasOff ? 1 - t * 2 : t * 2;
      CGFloat height = MAX(2, screen.size.height * MAX(0, MIN(open, 1)));
      CGFloat width = screen.size.width * (wasOff ? MIN(1, 2 - t * 2) : 1);

      [[NSColor blackColor] set];
      NSRectFill(screen);
      [IMColor(0.85, 0.93, 1, 1 - t * 0.8) set];
      NSRectFillUsingOperation(NSMakeRect(NSMidX(screen) - width / 2,
                                          NSMidY(screen) - height / 2, width, height),
                               NSCompositeSourceOver);
    }
  /* A faint reflection in the glass. */
  IMShade([NSBezierPath bezierPathWithRect:
             NSMakeRect(screen.origin.x, screen.origin.y,
                        screen.size.width, floor(screen.size.height / 4))],
          IMColor(1, 1, 1, 0.07), IMColor(1, 1, 1, 0), YES);
}

/* Where the Alto's screen is in the view. */
- (NSRect) screenRect
{
  NSSize size = [self bounds].size;
  CGFloat scale = MIN(size.width / IM_ALTO_WIDTH, size.height / IM_ALTO_HEIGHT);

  if ([[NSUserDefaults standardUserDefaults] boolForKey: IMPrefWholeScale]
      && scale > 1)
    {
      scale = floor(scale);
    }
  CGFloat width = floor(IM_ALTO_WIDTH * scale), height = floor(IM_ALTO_HEIGHT * scale);

  return NSMakeRect(floor((size.width - width) / 2),
                    floor((size.height - height) / 2), width, height);
}

- (void) drawRect: (NSRect)dirty
{
  if ([self isDark])
    {
      return;
    }
  [[NSColor blackColor] set];
  NSRectFill([self bounds]);
  BOOL still = NSIsEmptyRect(_moving);
  NSRect screen = still ? [self screenRect] : _moving;
  /* Whole multiples stay sharp, and need no filtering. */
  BOOL sharp = fmod(screen.size.width, IM_ALTO_WIDTH) == 0;

  [[NSGraphicsContext currentContext] setImageInterpolation:
    still && !sharp ? NSImageInterpolationHigh
    : sharp ? NSImageInterpolationNone : NSImageInterpolationLow];
  [(tube ?: bitmap) drawInRect: screen fromRect: NSZeroRect
           operation: NSCompositeSourceOver fraction: 1
      respectFlipped: YES hints: nil];
  [self drawTube: screen];
}

- (void) resetCursorRects
{
  if ([[NSUserDefaults standardUserDefaults] boolForKey: IMPrefHidePointer])
    {
      /* A cursor of nothing: the Alto draws its own. */
      /* X needs real, clear pixels to make a cursor from. */
      NSImage *empty = [[NSImage alloc] initWithSize: NSMakeSize(16, 16)];
      NSBitmapImageRep *clear = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes: NULL
                      pixelsWide: 16
                      pixelsHigh: 16
                   bitsPerSample: 8
                 samplesPerPixel: 4
                        hasAlpha: YES
                        isPlanar: NO
                  colorSpaceName: NSDeviceRGBColorSpace
                     bytesPerRow: 0
                    bitsPerPixel: 0];

      memset([clear bitmapData], 0, [clear bytesPerRow] * 16);
      [empty addRepresentation: clear];
      NSCursor *none = [[NSCursor alloc] initWithImage: empty
                                               hotSpot: NSZeroPoint];

      [self addCursorRect: [self screenRect] cursor: none];
    }
}

/* Keyboard */

- (void) keyDown: (NSEvent *)event
{
  if (([event modifierFlags] & NSCommandKeyMask) != 0)
    {
      [super keyDown: event];
      return;
    }
  if ([event isARepeat])
    {
      return;
    }
  /* What the key produced counts, so that any layout works.  Keys that
     print nothing, or not with Control, go by the key itself. */
  NSString *produced = [event characters];
  NSString *bare = [event charactersIgnoringModifiers];
  IMKey key;
  BOOL shifted;

  if ([produced length] > 0
      && IMKeyTyped([produced characterAtIndex: 0], &key, &shifted))
    {
      wanted = @(shifted);
      [shifts setObject: wanted forKey: @([event keyCode])];
      [self syncShift];
    }
  else
    {
      if ([bare length] == 0)
        {
          return;
        }
      key = IMKeyForCharacter([bare characterAtIndex: 0]);
      if (key.kind == IMKeyNone)
        {
          return;
        }
    }
  [pressed setObject: [NSValue valueWithBytes: &key objCType: @encode(IMKey)]
              forKey: @([event keyCode])];
  [emulation playNoise: key.kind == IMKeyKeyset ? IMNoisePaddle : IMNoiseKey];
  [self send: key down: YES];
}

- (void) keyUp: (NSEvent *)event
{
  NSValue *value = [pressed objectForKey: @([event keyCode])];
  IMKey key;

  if (value != nil)
    {
      [value getValue: &key];
      [pressed removeObjectForKey: @([event keyCode])];
      [self send: key down: NO];
      [shifts removeObjectForKey: @([event keyCode])];
      if ([shifts count] == 0)
        {
          wanted = nil;
          [self syncShift];
        }
    }
}

/* The Alto's Shift keys: as held here, but while a character is typed as the
   Alto needs them for it. */
- (void) syncShift
{
  BOOL left = leftShift, right = rightShift;

  if (wanted != nil && ![wanted boolValue])
    {
      left = right = NO;
    }
  else if (wanted != nil && !left && !right)
    {
      left = YES;
    }
  if (left != sentLeft)
    {
      [emulation altoKey: IMAltoShift() down: left];
      sentLeft = left;
    }
  if (right != sentRight)
    {
      [emulation altoKey: IMAltoRightShift() down: right];
      sentRight = right;
    }
}

- (void) send: (IMKey)key down: (BOOL)down
{
  if (key.kind == IMKeyAlto)
    {
      [emulation altoKey: key.code down: down];
    }
  else
    {
      [emulation keysetKey: key.code down: down];
    }
}

- (void) flagsChanged: (NSEvent *)event
{
  NSUInteger flags = [event modifierFlags];
  unsigned short code = [event keyCode];
  BOOL shift = (flags & NSShiftKeyMask) != 0;
  BOOL left = leftShift, right = rightShift;
  NSUInteger mask = [[[NSUserDefaults standardUserDefaults]
    stringForKey: IMPrefControlKey] isEqualToString: @"alternate"]
    ? NSAlternateKeyMask : NSControlKeyMask;
  BOOL ctrl = (flags & mask) != 0;

  if (!shift)
    {
      left = right = NO;
    }
  else if (code == IMRightShiftCode)
    {
      right = !right;
    }
  else if (code == IMLeftShiftCode || (!left && !right))
    {
      left = !left;
    }
  if (left != leftShift || right != rightShift)
    {
      leftShift = left;
      rightShift = right;
      [self syncShift];
    }
  if (ctrl != control)
    {
      [emulation altoKey: IMAltoControl() down: ctrl];
      control = ctrl;
    }
}

/* Mouse */

- (void) follow: (NSEvent *)event
{
  NSPoint point = [self convertPoint: [event locationInWindow] fromView: nil];
  NSRect screen = [self screenRect];
  int x = (int)((point.x - screen.origin.x) * IM_ALTO_WIDTH / screen.size.width);
  int y = (int)((point.y - screen.origin.y) * IM_ALTO_HEIGHT / screen.size.height);

  [emulation moveMouseToX: MAX(0, MIN(x, IM_ALTO_WIDTH - 1))
                        y: MAX(0, MIN(y, IM_ALTO_HEIGHT - 1))];
}

- (void) press: (int)host button: (int)alto event: (NSEvent *)event
{
  [[self window] makeFirstResponder: self];
  [self follow: event];
  buttons[host] = alto;
  [emulation playNoise: IMNoiseButton];
  [emulation mouseButton: alto down: YES];
}

- (void) release: (int)host event: (NSEvent *)event
{
  [self follow: event];
  [emulation mouseButton: buttons[host] down: NO];
}

/* The first click from across the desk only leans towards the screen. */
- (void) mouseDown: (NSEvent *)event
{
  if ([[self superview] respondsToSelector: @selector(leanIn)]
      && [(IMSceneView *)[self superview] leanIn])
    {
      [[self window] makeFirstResponder: self];
      return;
    }
  BOOL alt = ([event modifierFlags] & NSAlternateKeyMask) != 0
    && [[NSUserDefaults standardUserDefaults] boolForKey: IMPrefAltClick];

  [self press: 0 button: alt ? IMYellow : IMRed event: event];
}

- (void) mouseUp: (NSEvent *)event
{
  [self release: 0 event: event];
}

- (void) otherMouseDown: (NSEvent *)event
{
  [self press: 1 button: IMYellow event: event];
}

- (void) otherMouseUp: (NSEvent *)event
{
  [self release: 1 event: event];
}

- (void) rightMouseDown: (NSEvent *)event
{
  [self press: 2 button: IMBlue event: event];
}

- (void) rightMouseUp: (NSEvent *)event
{
  [self release: 2 event: event];
}

- (void) mouseMoved: (NSEvent *)event
{
  NSPoint point = [self convertPoint: [event locationInWindow] fromView: nil];

  if (NSPointInRect(point, [self bounds])
      && [emulation focusedMachine] == _machine)
    {
      [self follow: event];
    }
}

- (void) mouseDragged: (NSEvent *)event
{
  [self follow: event];
}

- (void) otherMouseDragged: (NSEvent *)event
{
  [self follow: event];
}

- (void) rightMouseDragged: (NSEvent *)event
{
  [self follow: event];
}
@end
