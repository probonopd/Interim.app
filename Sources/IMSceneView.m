/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMSceneView.h"
#import "IMArt.h"
#import "IMKeyMap.h"
#import "IMMachineWindow.h"
#import "IMScene.h"

static const NSTimeInterval LEANING = 0.45;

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
  NSDictionary *alone;
  NSMutableSet *held;            /* parts that show as pressed */
  NSSet *glowing;                /* lamps that are on */
  NSString *pressing;
  NSString *shown;
  IMFraming framing, from;
  NSTimeInterval leaning;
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
  _status = @"";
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
    }
  sunk = IMPicture(@"desk-down.jpg");
  lit = IMPicture(@"desk-lit.jpg");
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
  leaning = 0;
  framing = [self wantedFraming];
  [self arrange];
}

- (IMFraming) wantedFraming
{
  return [scene framingForView: [self bounds].size close: _close || _withoutDesk];
}

/* The monitor of one Alto of a room, in the view. */
- (NSRect) monitorOfMachine: (NSUInteger)i
{
  NSSize view = [self bounds].size;
  NSArray *size = [alone objectForKey: @"size"];
  CGFloat w = [[size objectAtIndex: 0] doubleValue];
  CGFloat h = [[size objectAtIndex: 1] doubleValue];
  NSUInteger count = [screens count];
  BOOL near = _close || _withoutDesk;
  /* Above the keyboard when the desk is shown. */
  CGFloat room = near ? view.height : floor(view.height * 0.7);
  CGFloat scale = MIN(view.width / (count * w), room / h);

  return NSMakeRect(floor((view.width - count * w * scale) / 2 + i * w * scale),
                    floor(room - h * scale - (near ? (room - h * scale) / 2 : 0)),
                    floor(w * scale), floor(h * scale));
}

- (NSRect) screenFrame: (NSUInteger)i
{
  if ([screens count] == 1)
    {
      return NSIntegralRect(IMFramed(framing, [scene rect: @"screen"]));
    }
  NSRect box = [self monitorOfMachine: i];
  NSRect screen = IMRectFromArray([alone objectForKey: @"screen"]);
  IMFraming f = { box.size.width / [[[alone objectForKey: @"size"] objectAtIndex: 0]
                                     doubleValue], box.origin };

  return NSIntegralRect(IMFramed(f, screen));
}

- (void) arrange
{
  for (NSUInteger i = 0; i < [screens count]; i++)
    {
      NSView *screen = [screens objectAtIndex: i];

      [screen setFrame: [self screenFrame: i]];
      [[self window] invalidateCursorRectsForView: screen];
    }
  [self setNeedsDisplay: YES];
}

- (void) setWithoutDesk: (BOOL)without
{
  _withoutDesk = without;
  framing = [self wantedFraming];
  [self arrange];
}

- (void) toggleClose
{
  _close = !_close;
  from = framing;
  leaning = [NSDate timeIntervalSinceReferenceDate];
  if ([screens count] > 1)
    {
      leaning = 0;
      framing = [self wantedFraming];
    }
  [self arrange];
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
- (void) lean
{
  if (leaning == 0)
    {
      return;
    }
  double t = MIN(1, ([NSDate timeIntervalSinceReferenceDate] - leaning) / LEANING);
  double eased = t * t * (3 - 2 * t);
  IMFraming to = [self wantedFraming];

  framing.scale = from.scale + (to.scale - from.scale) * eased;
  framing.origin.x = floor(from.origin.x + (to.origin.x - from.origin.x) * eased);
  framing.origin.y = floor(from.origin.y + (to.origin.y - from.origin.y) * eased);
  if (t >= 1)
    {
      leaning = 0;
    }
  [self arrange];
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
  if (![on isEqualToSet: (NSSet *)glowing] || ![pressed isEqualToSet: held]
      || ![shown isEqualToString: _status])
    {
      glowing = on;
      held = pressed;
      shown = _status;
      [self setNeedsDisplay: YES];
    }
  [self lean];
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

/* The keys that are down and the lamps that are on. */
- (void) drawStatesWithFraming: (IMFraming)f
{
  for (NSString *part in held)
    {
      [self draw: sunk piece: NSInsetRect([scene patchOf: part], 5, 5) framing: f];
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
  BOOL near = _close || _withoutDesk;
  IMFraming f = framing;

  [[NSGraphicsContext currentContext]
    setImageInterpolation: NSImageInterpolationHigh];
  [IMColor(0.11, 0.09, 0.08, 1) set];
  NSRectFill([self bounds]);
  if (!single)
    {
      /* The wall, then the desk under the monitors when it is shown. */
      f = [scene framingForView: [self bounds].size close: NO];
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
      /* Written on the note on the wall, as far as the monitor leaves it. */
      NSRect note = [scene rect: @"note"];

      note.size.width = MIN(NSMaxX(note), [scene rect: @"monitor"].origin.x) - note.origin.x;
      note = IMFramed(f, NSInsetRect(note, 8, 8));
      IMText(_status, note, MAX(8, floor(f.scale * 24)), NO, IMColor(0.16, 0.12, 0.06, 1),
             NSLeftTextAlignment);
    }
}

/* Where in the picture of the desk a click was. */
- (NSPoint) picturePoint: (NSEvent *)event
{
  NSPoint p = [self convertPoint: [event locationInWindow] fromView: nil];
  IMFraming f = framing;

  if ([screens count] > 1)
    {
      f = [scene framingForView: [self bounds].size close: NO];
      f.origin.y = [self bounds].size.height - f.scale * scene.size.height;
    }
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
  BOOL near = _close || _withoutDesk;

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
