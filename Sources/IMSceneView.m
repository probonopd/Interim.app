/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMSceneView.h"
#import "IMArt.h"
#import "IMKeyMap.h"
#import "IMMachineWindow.h"
#import "IMPreferences.h"
#import "IMScreenView.h"
#import "IMScene.h"

static const NSTimeInterval LEANING = 0.5;

/* The key of the keyboard or keyset, or the mouse button, of a part. */
static IMKey IMKeyOfPart(NSString *part)
{
  NSString *name = [part substringFromIndex: [part rangeOfString: @":"].location + 1];
  IMKey key = { IMKeyAlto, 0 };

  if ([part hasPrefix: @"keyset:"])
    {
      key.kind = IMKeyKeyset;
      key.code = [name intValue];
    }
  else if ([name length] == 1)
    {
      unichar c = [name characterAtIndex: 0];

      return IMKeyForCharacter(c);
    }
  else
    {
      NSDictionary *codes = @{
        @"esc": @(IMKeyForCharacter(27).code), @"tab": @(IMKeyForCharacter('\t').code),
        @"return": @(IMKeyForCharacter('\r').code), @"bs": @(IMKeyForCharacter(8).code),
        @"del": @(IMKeyForCharacter(NSDeleteFunctionKey).code),
        @"space": @(IMKeyForCharacter(' ').code),
        @"arrow": @(IMKeyForCharacter(NSLeftArrowFunctionKey).code),
        @"lf": @(IMAltoLineFeed()), @"lock": @(IMAltoLock()),
        @"ctrl": @(IMAltoControl()), @"shift": @(IMAltoShift()),
        @"rshift": @(IMAltoRightShift()), @"top": @(IMAltoBlankTop()),
        @"middle": @(IMAltoBlankMiddle()), @"bottom": @(IMAltoBlankBottom()) };
      NSNumber *code = [codes objectForKey: name];

      key.kind = code != nil ? IMKeyAlto : IMKeyNone;
      key.code = [code intValue];
    }
  return key;
}

/* AltoKey's MouseButton. */
static int IMButtonOfPart(NSString *part)
{
  return [part hasSuffix: @"red"] ? 0 : [part hasSuffix: @"blue"] ? 1 : 2;
}

@implementation IMSceneView
{
  IMEmulation *emulation;
  __weak IMMachineWindow *owner;
  NSArray *screens;
  NSArray *names;
  IMScene *scene;
  NSImage *desk, *sunk, *lit, *bare, *monitor;
  NSImage *blackMouse, *blackSunk;   /* only the piece round the mouse */
  NSDictionary *alone;
  NSMutableSet *held;            /* parts that show as pressed */
  NSSet *glowing;                /* lamps that are on */
  NSArray *parts;                /* their names, which the tooltips point to */
  NSString *pressing;
  IMFraming framing;
  NSTimeInterval leaning;
  NSTimer *motion;               /* runs while leaning */
  double progress;               /* 0 at the desk, 1 close up */
  double fromProgress;
  unsigned flash[3];             /* refreshes a lamp stays on */
}

- (instancetype) initWithEmulation: (IMEmulation *)e owner: (IMMachineWindow *)o
                           screens: (NSArray *)s names: (NSArray *)n
{
  if ((self = [super initWithFrame: NSMakeRect(0, 0, 100, 100)]) == nil)
    {
      return nil;
    }
  emulation = e;
  owner = o;
  screens = [s copy];
  names = [n copy];
  held = [NSMutableSet set];
  glowing = [NSSet set];
  NSData *data = [NSData dataWithContentsOfFile:
    [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent: @"Art/layout.json"]];
  NSDictionary *layout = data == nil ? nil
    : [NSJSONSerialization JSONObjectWithData: data options: 0 error: NULL];
  if (layout == nil)
    {
      NSLog(@"Art/layout.json is missing from the app");
      return nil;
    }
  scene = [[IMScene alloc] initWithLayout: layout];
  parts = [scene parts];
  alone = [layout objectForKey: @"alone"];
  if ([screens count] == 1)
    {
      desk = IMPicture(@"desk.jpg");
    }
  else
    {
      bare = IMPicture(@"desk-bare.jpg");
      monitor = IMPicture(@"monitor.png");
      _close = YES;
      progress = 1;
    }
  sunk = IMPicture(@"desk-down.jpg");
  lit = IMPicture(@"desk-lit.jpg");
  blackMouse = IMPicture(@"mouse-black.jpg");
  blackSunk = IMPicture(@"mouse-black-down.jpg");
  for (NSView *screen in screens)
    {
      [self addSubview: screen];
    }
  return self;
}

- (BOOL) isFlipped
{
  return YES;
}

- (BOOL) isOpaque
{
  return YES;
}

- (BOOL) acceptsFirstMouse: (NSEvent *)event
{
  return YES;
}

- (NSSize) naturalSize
{
  NSSize size = scene.size;

  if ([screens count] == 1)
    {
      return _withoutDesk ? [scene rect: @"monitor"].size : size;
    }
  NSSize one = IMRectFromArray(@[ @0, @0, [[alone objectForKey: @"size"] objectAtIndex: 0],
                                  [[alone objectForKey: @"size"] objectAtIndex: 1] ]).size;
  return NSMakeSize(one.width * [screens count], one.height);
}

- (void) resizeSubviewsWithOldSize: (NSSize)old
{
  [self rest];
}

- (BOOL) near
{
  return _close || _withoutDesk;
}

- (BOOL) whole
{
  return [[NSUserDefaults standardUserDefaults] boolForKey: IMPrefWholeScale];
}

- (IMFraming) framingWhenClose: (BOOL)close
{
  return [scene framingForView: [self bounds].size close: close whole: [self whole]];
}

/* Ends any movement and shows what is wanted. */
- (void) rest
{
  [motion invalidate];
  motion = nil;
  leaning = 0;
  progress = [self near] ? 1 : 0;
  framing = [self framingWhenClose: [self near]];
  for (IMScreenView *screen in screens)
    {
      screen.moving = NSZeroRect;
    }
  [self arrange];
  [self tellTips];
}

- (void) tip: (NSRect)rect about: (NSString *)what
{
  if (!NSIsEmptyRect(rect))
    {
      [self addToolTipRect: rect owner: self
                  userData: (__bridge void *)what];
    }
}

/* Tooltips for what can be seen and clicked, where it now is. */
- (void) tellTips
{
  [self removeAllToolTips];
  if ([screens count] > 1 && [self near])
    {
      return;
    }
  IMFraming f = [self pictureFraming];

  for (NSString *part in parts)
    {
      [self tip: IMFramed(f, [scene hitOf: part]) about: part];
    }
  if (![self near])
    {
      [self tip: IMFramed(f, [scene rect: @"cartridges"]) about: @"cartridges"];
    }
  if ([screens count] == 1 && !_withoutDesk)
    {
      /* The monitor's frame, in strips round the screen. */
      NSRect m = IMFramed(f, [scene rect: @"monitor"]);
      NSRect s = [[screens firstObject] frame];

      [self tip: NSMakeRect(NSMinX(m), NSMinY(m), m.size.width, NSMinY(s) - NSMinY(m))
          about: @"monitor"];
      [self tip: NSMakeRect(NSMinX(m), NSMaxY(s), m.size.width, NSMaxY(m) - NSMaxY(s))
          about: @"monitor"];
      [self tip: NSMakeRect(NSMinX(m), NSMinY(s), NSMinX(s) - NSMinX(m), s.size.height)
          about: @"monitor"];
      [self tip: NSMakeRect(NSMaxX(s), NSMinY(s), NSMaxX(m) - NSMaxX(s), s.size.height)
          about: @"monitor"];
    }
}

- (NSString *) view: (NSView *)view stringForToolTip: (NSToolTipTag)tag
              point: (NSPoint)point userData: (void *)data
{
  return IMPartDescription((__bridge NSString *)data);
}

/* The monitor of one Alto of a room, in the view. */
- (NSRect) monitorOfMachine: (NSUInteger)i close: (BOOL)close
{
  NSSize view = [self bounds].size;
  NSArray *size = [alone objectForKey: @"size"];
  CGFloat w = [[size objectAtIndex: 0] doubleValue];
  CGFloat h = [[size objectAtIndex: 1] doubleValue];
  NSRect screen = IMRectFromArray([alone objectForKey: @"screen"]);
  NSUInteger count = [screens count];

  if (close)
    {
      /* The screens side by side, each as large as its share allows. */
      CGFloat multiple = MIN(view.width / count / IM_ALTO_WIDTH,
                             view.height / IM_ALTO_HEIGHT);
      if ([self whole] && multiple >= 1)
        {
          multiple = floor(multiple);
        }
      CGFloat scale = multiple * IM_ALTO_HEIGHT / screen.size.height;

      return NSMakeRect(view.width / 2 + (i - count / 2.0) * view.width / count
                        + view.width / count / 2 - scale * NSMidX(screen),
                        view.height / 2 - scale * NSMidY(screen), scale * w, scale * h);
    }
  /* Above the keyboard. */
  CGFloat room = floor(view.height * 0.7);
  CGFloat scale = MIN(view.width / (count * w), room / h);

  return NSMakeRect(floor((view.width - count * w * scale) / 2 + i * w * scale),
                    floor(room - h * scale), floor(w * scale), floor(h * scale));
}

- (NSRect) monitorOfMachine: (NSUInteger)i
{
  return IMRectBetween([self monitorOfMachine: i close: NO],
                       [self monitorOfMachine: i close: YES], progress);
}

/* The screen of an Alto in the view when at rest. */
- (NSRect) screenFrame: (NSUInteger)i close: (BOOL)close
{
  NSRect screen;

  if ([screens count] == 1)
    {
      screen = IMFramed([self framingWhenClose: close], [scene rect: @"screen"]);
    }
  else
    {
      NSRect box = [self monitorOfMachine: i close: close];
      IMFraming f = { box.size.width / [[[alone objectForKey: @"size"] objectAtIndex: 0]
                                         doubleValue], box.origin };

      screen = IMFramed(f, IMRectFromArray([alone objectForKey: @"screen"]));
    }
  CGFloat multiple = screen.size.height / IM_ALTO_HEIGHT;

  if (close && [self whole] && multiple > 0.999)
    {
      /* Exactly the multiple, not a pixel more or less. */
      CGFloat n = round(multiple);

      return NSMakeRect(round(NSMidX(screen) - n * IM_ALTO_WIDTH / 2),
                        round(NSMidY(screen) - n * IM_ALTO_HEIGHT / 2),
                        n * IM_ALTO_WIDTH, n * IM_ALTO_HEIGHT);
    }
  return NSIntegralRect(screen);
}

/* Where the Alto's picture is in a screen of that frame, in this view. */
- (NSRect) pictureIn: (NSRect)frame
{
  CGFloat scale = MIN(frame.size.width / IM_ALTO_WIDTH,
                      frame.size.height / IM_ALTO_HEIGHT);

  if ([self whole] && scale >= 1)
    {
      scale = floor(scale + 0.001);
    }
  CGFloat w = floor(IM_ALTO_WIDTH * scale), h = floor(IM_ALTO_HEIGHT * scale);

  return NSMakeRect(frame.origin.x + floor((frame.size.width - w) / 2),
                    frame.origin.y + floor((frame.size.height - h) / 2), w, h);
}

- (void) arrange
{
  for (NSUInteger i = 0; i < [screens count]; i++)
    {
      IMScreenView *screen = [screens objectAtIndex: i];

      if (leaning == 0)
        {
          [screen setFrame: [self screenFrame: i close: [self near]]];
          [[self window] invalidateCursorRectsForView: screen];
        }
      else
        {
          NSRect far = [self screenFrame: i close: NO];
          NSRect near = [self screenFrame: i close: YES];
          NSRect frame = NSIntegralRect(IMRectBetween(far, near, progress));
          NSRect picture = IMRectBetween([self pictureIn: far], [self pictureIn: near],
                                         progress);

          [screen setFrame: frame];
          screen.moving = NSOffsetRect(picture, -frame.origin.x, -frame.origin.y);
        }
      [screen setNeedsDisplay: YES];
    }
  [self setNeedsDisplay: YES];
}

- (void) setWithoutDesk: (BOOL)without
{
  _withoutDesk = without;
  [self rest];
}

- (void) toggleClose
{
  _close = !_close;
  fromProgress = progress;
  leaning = [NSDate timeIntervalSinceReferenceDate];
  if (motion == nil)
    {
      motion = [NSTimer scheduledTimerWithTimeInterval: 1.0 / 60 target: self
        selector: @selector(lean:) userInfo: nil repeats: YES];
      [[NSRunLoop currentRunLoop] addTimer: motion forMode: NSEventTrackingRunLoopMode];
    }
}

- (BOOL) leanIn
{
  if (_close || _withoutDesk)
    {
      return NO;
    }
  [self toggleClose];
  return YES;
}

/* One frame of the movement towards or away from the screen. */
- (void) lean: (NSTimer *)timer
{
  double t = MIN(1, ([NSDate timeIntervalSinceReferenceDate] - leaning) / LEANING);
  double to = [self near] ? 1 : 0;

  if (t >= 1)
    {
      [self rest];
      return;
    }
  progress = fromProgress + (to - fromProgress) * IMEase(t);
  framing = IMFramingBetween([self framingWhenClose: NO], [self framingWhenClose: YES],
                             progress, [scene rect: @"screen"]);
  [self arrange];
  [[self window] displayIfNeeded];
}

- (BOOL) isPartHeld: (NSString *)part
{
  if ([part hasPrefix: @"keyset:"])
    {
      return ([emulation keysetHeld] & (1u << IMKeyOfPart(part).code)) != 0;
    }
  if ([part hasPrefix: @"mouse:"])
    {
      return ([emulation mouseHeld] & (1u << IMButtonOfPart(part))) != 0;
    }
  if ([part hasPrefix: @"key:"])
    {
      return [emulation isKeyHeld: IMKeyOfPart(part).code];
    }
  if ([part isEqualToString: @"drive:power"])
    {
      /* The switch stays in while the Alto runs. */
      return ![emulation isOff: [emulation focusedMachine]];
    }
  return [part isEqualToString: pressing]
    || ([part isEqualToString: @"drive:white"] && [emulation paused]);
}

- (void) refresh
{
  IMLights now = [emulation lightsOfMachine: [emulation focusedMachine]];
  BOOL busy[3] = { now.reading[0] || now.reading[1], now.writing[0] || now.writing[1],
                   now.seeking[0] || now.seeking[1] };
  static NSString *const lamps[3] = { @"drive:yellow", @"drive:orange", @"drive:red" };
  NSMutableSet *on = [NSMutableSet set], *pressed = [NSMutableSet set];

  if (busy[2])
    {
      [emulation playNoise: IMNoiseSeek];
    }
  for (int i = 0; i < 3; i++)
    {
      flash[i] = busy[i] ? 3 : flash[i] > 0 ? flash[i] - 1 : 0;
      if (flash[i] > 0)
        {
          [on addObject: lamps[i]];
        }
    }
  if ([emulation paused])
    {
      [on addObject: @"drive:white"];
    }
  for (NSString *part in [scene parts])
    {
      if ([self isPartHeld: part])
        {
          [pressed addObject: part];
        }
    }
  if (![on isEqualToSet: (NSSet *)glowing] || ![pressed isEqualToSet: held])
    {
      glowing = on;
      held = pressed;
      [self setNeedsDisplay: YES];
    }
}

/* Draws the piece of the picture that lies at "piece" into the view. */
- (void) draw: (NSImage *)picture piece: (NSRect)piece framing: (IMFraming)f
{
  /* The image's origin is at its bottom left. */
  NSRect source = NSMakeRect(piece.origin.x, [picture size].height - NSMaxY(piece),
                             piece.size.width, piece.size.height);

  [picture drawInRect: IMFramed(f, piece) fromRect: source
            operation: NSCompositeSourceOver fraction: 1
       respectFlipped: YES hints: nil];
}

/* Where the view is wider than the picture, the wall and the desk go on.
   Only the left edge of the picture has nothing but those two. */
- (void) continue: (NSImage *)picture framing: (IMFraming)f
{
  NSRect covered = IMFramed(f, NSMakeRect(0, 0, scene.size.width, scene.size.height));
  CGFloat width = [self bounds].size.width;

  if (covered.origin.x < 1)
    {
      return;
    }
  for (int side = 0; side < 2; side++)
    {
      [picture drawInRect: NSMakeRect(side == 0 ? 0 : NSMaxX(covered) - 1, covered.origin.y,
                                      side == 0 ? covered.origin.x + 1
                                                : width - NSMaxX(covered) + 1,
                                      covered.size.height)
                 fromRect: NSMakeRect(1, 0, 2, scene.size.height)
                operation: NSCompositeSourceOver fraction: 1
           respectFlipped: YES hints: nil];
    }
}

/* The keys that are down and the lamps that are on, and the mouse with black
   buttons when they are not to be colored. */
- (void) drawStatesWithFraming: (IMFraming)f
{
  BOOL black = ![[NSUserDefaults standardUserDefaults] boolForKey: IMPrefColorMouse];
  NSRect mouse = [scene rect: @"blackMouse"];

  if (black)
    {
      [blackMouse drawInRect: IMFramed(f, mouse) fromRect: NSZeroRect
                   operation: NSCompositeSourceOver fraction: 1
              respectFlipped: YES hints: nil];
    }
  for (NSString *part in held)
    {
      NSRect piece = NSInsetRect([scene patchOf: part], 5, 5);
      NSArray *outline = [scene outlineOf: part];

      [NSGraphicsContext saveGraphicsState];
      if (outline != nil)
        {
          NSBezierPath *clip = [NSBezierPath bezierPath];

          for (NSUInteger i = 0; i + 1 < [outline count]; i += 2)
            {
              NSPoint p = NSMakePoint(f.origin.x + f.scale * [outline[i] doubleValue],
                                      f.origin.y + f.scale * [outline[i + 1] doubleValue]);

              if (i == 0)
                {
                  [clip moveToPoint: p];
                }
              else
                {
                  [clip lineToPoint: p];
                }
            }
          [clip closePath];
          [clip addClip];
        }
      if (black && [part hasPrefix: @"mouse:"])
        {
          /* This picture starts where the mouse does. */
          IMFraming own = { f.scale, IMFramed(f, mouse).origin };

          [self draw: blackSunk
               piece: NSOffsetRect(piece, -mouse.origin.x, -mouse.origin.y)
             framing: own];
        }
      else
        {
          [self draw: sunk piece: piece framing: f];
        }
      [NSGraphicsContext restoreGraphicsState];
    }
  for (NSString *lamp in glowing)
    {
      [self draw: lit piece: NSInsetRect([scene patchOf: lamp], 3, 3) framing: f];
    }
}

- (void) drawRect: (NSRect)dirty
{
  NSSize size = scene.size;
  BOOL single = [screens count] == 1;
  BOOL near = [self near] && leaning == 0;
  IMFraming f = framing;

  /* The fine filter is too slow for a movement. */
  [[NSGraphicsContext currentContext] setImageInterpolation:
    leaning == 0 ? NSImageInterpolationHigh : NSImageInterpolationLow];
  [IMColor(0.11, 0.09, 0.08, 1) set];
  NSRectFill([self bounds]);
  if (!single)
    {
      /* The wall, then the desk under the monitors when it is shown. */
      f = [self framingWhenClose: NO];
      f.origin.y = [self bounds].size.height - f.scale * size.height;
      [self draw: bare piece: NSMakeRect(0, 0, size.width, 80)
         framing: (IMFraming){ [self bounds].size.width / size.width, NSZeroPoint }];
      [IMColor(0.45, 0.42, 0.37, 1) set];
      NSRectFill([self bounds]);
      if (!near)
        {
          [self draw: bare piece: NSMakeRect(0, 0, size.width, size.height) framing: f];
          [self continue: bare framing: f];
          [self drawStatesWithFraming: f];
        }
      for (NSUInteger i = 0; i < [screens count]; i++)
        {
          NSRect box = [self monitorOfMachine: i];

          [monitor drawInRect: box fromRect: NSZeroRect
                    operation: NSCompositeSourceOver fraction: 1
               respectFlipped: YES hints: nil];
          IMText([names objectAtIndex: i],
                 NSMakeRect(box.origin.x, NSMaxY(box) - 16, box.size.width, 15), 11,
                 i == [emulation focusedMachine], [NSColor blackColor],
                 NSCenterTextAlignment);
        }
    }
  else
    {
      [self draw: desk piece: NSMakeRect(0, 0, size.width, size.height) framing: f];
      [self continue: desk framing: f];
      [self drawStatesWithFraming: f];
    }
}

/* Where the picture of the desk with its things lies, at rest. */
- (IMFraming) pictureFraming
{
  if ([screens count] == 1)
    {
      return framing;
    }
  IMFraming f = [self framingWhenClose: NO];

  f.origin.y = [self bounds].size.height - f.scale * scene.size.height;
  return f;
}

/* Where in the picture of the desk a click was. */
- (NSPoint) picturePoint: (NSEvent *)event
{
  NSPoint p = [self convertPoint: [event locationInWindow] fromView: nil];
  IMFraming f = [self pictureFraming];

  return NSMakePoint((p.x - f.origin.x) / f.scale, (p.y - f.origin.y) / f.scale);
}

- (void) hold: (NSString *)part down: (BOOL)down
{
  IMKey key = IMKeyOfPart(part);

  if ([part hasPrefix: @"mouse:"])
    {
      [emulation mouseButton: IMButtonOfPart(part) down: down];
      [emulation playNoise: IMNoiseButton];
    }
  else if (key.kind == IMKeyKeyset)
    {
      [emulation keysetKey: key.code down: down];
      [emulation playNoise: IMNoisePaddle];
    }
  else if (key.kind == IMKeyAlto)
    {
      [emulation altoKey: key.code down: down];
      [emulation playNoise: IMNoiseKey];
    }
  [self refresh];
}

- (void) mouseDown: (NSEvent *)event
{
  NSPoint point = [self picturePoint: event];
  BOOL near = [self near];

  pressing = near && [screens count] > 1 ? nil : [scene partAt: point];
  if (pressing != nil)
    {
      if (![pressing hasPrefix: @"drive:"])
        {
          [self hold: pressing down: YES];
        }
      [self refresh];
    }
  else if (NSPointInRect(point, [scene rect: @"cartridges"]) && !near)
    {
      [NSApp sendAction: NSSelectorFromString(@"showLauncher:") to: nil from: self];
    }
  else if (!_withoutDesk)
    {
      /* The monitor's frame leans in, anything else leans back. */
      BOOL frame = [screens count] == 1
        && NSPointInRect(point, [scene rect: @"monitor"]);

      if (_close || frame)
        {
          [self toggleClose];
        }
    }
}

- (void) mouseUp: (NSEvent *)event
{
  NSString *part = pressing;
  BOOL inside = [part isEqualToString: [scene partAt: [self picturePoint: event]]];

  pressing = nil;
  if (part != nil && ![part hasPrefix: @"drive:"])
    {
      [self hold: part down: NO];
    }
  else if (inside)
    {
      [emulation playNoise: IMNoisePower];
      if ([part hasSuffix: @"power"])
        {
          [owner togglePower: self];
        }
      else if ([part hasSuffix: @"white"])
        {
          [owner togglePause: self];
        }
      else if ([part hasSuffix: @"yellow"])
        {
          [owner pressAbort: self];
        }
      else if ([part hasSuffix: @"orange"])
        {
          [owner saveScreenshot: self];
        }
      else
        {
          [owner savePrintedPages: self];
        }
    }
  [self refresh];
}

/* A right click keeps a key down, for chords with one pointer. */
- (void) rightMouseDown: (NSEvent *)event
{
  NSString *part = [scene partAt: [self picturePoint: event]];

  if (part != nil && ![part hasPrefix: @"drive:"])
    {
      [self hold: part down: ![self isPartHeld: part]];
    }
}
@end
