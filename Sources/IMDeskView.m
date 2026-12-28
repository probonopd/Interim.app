/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMDeskView.h"
#import "IMArt.h"
#import "IMKeyMap.h"
#import "IMMachineWindow.h"

/* Things to press. */
enum {
  PartNone = -1,
  PartPaddle = 0,        /* to 4 */
  PartButton = 5,        /* RED, YELLOW, BLUE as drawn from the left */
  PartKey = 8,           /* to 12: the Alto's own keys */
  PartPower = 13,
  PartPause,
  PartAbort,
  PartCamera,
  PartPrinter,
  PartCount
};

/* AltoKey's MouseButton of the buttons from the left. */
static const int buttonCodes[3] = { 0, 2, 1 };

@implementation IMDeskView
{
  IMEmulation *emulation;
  __weak IMMachineWindow *owner;
  IMLights lights;
  unsigned keyset, mouse;
  int pressing;
  NSString *shown;
}

- (instancetype) initWithEmulation: (IMEmulation *)e owner: (IMMachineWindow *)o
{
  if ((self = [super initWithFrame:
                 NSMakeRect(0, 0, IMDeskWidth, IMDeskHeight)]) != nil)
    {
      emulation = e;
      owner = o;
      pressing = PartNone;
      _status = @"";
    }
  return self;
}

- (BOOL) isFlipped
{
  return YES;
}

- (BOOL) acceptsFirstMouse: (NSEvent *)event
{
  return YES;
}

/* Where each thing is, from the top left. */
- (NSRect) frameOfPart: (int)part
{
  if (part < PartButton)
    {
      return NSMakeRect(20 + part * 40, 262, 36, 86);
    }
  if (part < PartKey)
    {
      return NSMakeRect(69 + (part - PartButton) * 34, 162, 30, 44);
    }
  if (part < PartPower)
    {
      return NSMakeRect(20 + (part - PartKey) * 40, 372, 36, 30);
    }
  switch (part)
    {
      case PartPower: return NSMakeRect(20, 428, 56, 56);
      case PartPause: return NSMakeRect(90, 434, 58, 30);
      case PartAbort: return NSMakeRect(158, 434, 58, 30);
      case PartCamera: return NSMakeRect(90, 470, 58, 30);
      default: return NSMakeRect(158, 470, 58, 30);
    }
}

- (void) refresh
{
  NSUInteger machine = [emulation focusedMachine];
  IMLights now = [emulation lightsOfMachine: machine];
  unsigned keys = [emulation keysetHeld], buttons = [emulation mouseHeld];

  if (now.seeking[0] || now.seeking[1])
    {
      [emulation playNoise: IMNoiseSeek];
    }
  if (memcmp(&now, &lights, sizeof now) != 0 || keys != keyset || buttons != mouse
      || ![shown isEqualToString: _status])
    {
      lights = now;
      keyset = keys;
      mouse = buttons;
      shown = _status;
      [self setNeedsDisplay: YES];
    }
}

- (void) drawDrive: (int)drive in: (NSRect)box
{
  IMShade(IMRounded(box, 5), IMColor(0.27, 0.27, 0.29, 1),
          IMColor(0.1, 0.1, 0.11, 1), YES);
  /* The slot, and how far the arm is in. */
  [IMColor(0, 0, 0, 1) set];
  NSRectFill(NSMakeRect(box.origin.x + 10, box.origin.y + 12, box.size.width - 20, 5));
  if (lights.loaded[drive])
    {
      [IMColor(0.75, 0.55, 0.2, 1) set];
      NSRectFill(NSMakeRect(box.origin.x + 16, box.origin.y + 13,
                            box.size.width - 32, 3));
      [IMColor(0.9, 0.3, 0.2, 1) set];
      NSRectFill(NSMakeRect(box.origin.x + 10
                              + (box.size.width - 24) * lights.cylinder[drive] / 406.0,
                            box.origin.y + 21, 4, 4));
    }
  IMLamp(NSMakePoint(box.origin.x + 14, NSMaxY(box) - 12), 4,
         IMColor(0.3, 1, 0.3, 1), lights.reading[drive]);
  IMLamp(NSMakePoint(box.origin.x + 34, NSMaxY(box) - 12), 4,
         IMColor(1, 0.35, 0.2, 1), lights.writing[drive]);
  IMText([NSString stringWithFormat: @"DP%d", drive],
         NSMakeRect(NSMaxX(box) - 36, NSMaxY(box) - 19, 30, 14), 10, YES,
         IMColor(0.85, 0.85, 0.85, 1), NSRightTextAlignment);
}

- (void) drawRect: (NSRect)dirty
{
  static NSString *const keyNames[] = { @"TOP", @"MID", @"BOT", @"LF", @"LOCK" };
  NSRect bounds = [self bounds];

  IMCabinet(NSInsetRect(bounds, 8, IMDeskMargin), 14, YES);
  /* The speaker fills what room is left below. */
  [IMColor(0.2, 0.17, 0.12, 0.8) set];
  for (CGFloat y = IMDeskHeight - 4; y < bounds.size.height - 32; y += 9)
    {
      [IMRounded(NSMakeRect(40, y, bounds.size.width - 80, 3), 1.5) fill];
    }
  [self drawDrive: 0 in: NSMakeRect(20, 22, 96, 54)];
  [self drawDrive: 1 in: NSMakeRect(120, 22, 96, 54)];

  /* The note with what is going on. */
  NSRect note = NSMakeRect(20, 84, 196, 56);
  [IMColor(1, 0.94, 0.55, 1) set];
  NSRectFill(note);
  IMText(_status, NSInsetRect(note, 6, 3), 10, NO, IMColor(0.15, 0.12, 0.05, 1),
         NSCenterTextAlignment);

  /* The mouse, with its cord. */
  [IMColor(0.2, 0.18, 0.16, 1) set];
  NSBezierPath *cord = [NSBezierPath bezierPath];
  [cord moveToPoint: NSMakePoint(118, 156)];
  [cord curveToPoint: NSMakePoint(216, 144) controlPoint1: NSMakePoint(118, 136)
       controlPoint2: NSMakePoint(180, 158)];
  [cord setLineWidth: 4];
  [cord stroke];
  IMCabinet(NSMakeRect(60, 154, 116, 92), 16, YES);
  IMText(@"RED   YEL   BLUE", NSMakeRect(60, 214, 116, 14), 9, YES,
         IMColor(0.25, 0.22, 0.18, 1), NSCenterTextAlignment);
  NSArray *colors = @[ IMColor(0.82, 0.18, 0.14, 1), IMColor(0.95, 0.76, 0.1, 1),
                       IMColor(0.14, 0.36, 0.8, 1) ];
  for (int i = 0; i < 3; i++)
    {
      IMCap([self frameOfPart: PartButton + i], 7, [colors objectAtIndex: i],
            (mouse & (1u << buttonCodes[i])) != 0, YES);
    }

  IMText(@"KEYSET   F5 to F9", NSMakeRect(20, 248, 196, 14), 9, YES,
         IMColor(0.25, 0.22, 0.18, 1), NSCenterTextAlignment);
  for (int i = 0; i < 5; i++)
    {
      IMCap([self frameOfPart: PartPaddle + i], 6, IMColor(0.2, 0.19, 0.18, 1),
            (keyset & (1u << i)) != 0, YES);
    }

  IMText(@"ALTO KEYS", NSMakeRect(20, 356, 196, 14), 9, YES,
         IMColor(0.25, 0.22, 0.18, 1), NSCenterTextAlignment);
  for (int i = 0; i < 5; i++)
    {
      NSRect key = [self frameOfPart: PartKey + i];

      IMCap(key, 5, IMColor(0.3, 0.28, 0.26, 1), pressing == PartKey + i, YES);
      IMText(keyNames[i], NSInsetRect(key, 0, 8), 8, YES,
             [NSColor whiteColor], NSCenterTextAlignment);
    }

  BOOL off = [emulation isOff: [emulation focusedMachine]];
  NSRect power = [self frameOfPart: PartPower];
  IMCap(power, 28, IMColor(0.75, 0.12, 0.1, 1), pressing == PartPower, YES);
  IMText(off ? @"BOOT" : @"OFF", NSInsetRect(power, 2, 20), 11, YES,
         [NSColor whiteColor], NSCenterTextAlignment);
  IMLamp(NSMakePoint(NSMidX(power), NSMaxY(power) + 12), 4,
         IMColor(1, 0.7, 0.15, 1), !off);
  NSArray *names = @[ [emulation paused] ? @"Resume" : @"Pause", @"Abort",
                      @"Picture", @"Printout" ];
  for (int i = 0; i < 4; i++)
    {
      NSRect button = [self frameOfPart: PartPause + i];

      IMCap(button, 6, IMColor(0.62, 0.6, 0.55, 1), pressing == PartPause + i, YES);
      IMText([names objectAtIndex: i], NSInsetRect(button, 1, 7), 10, YES,
             IMColor(0.08, 0.06, 0.04, 1), NSCenterTextAlignment);
    }

  /* What was printed lies in a tray. */
  NSUInteger pages = [emulation printedPages];
  for (NSUInteger i = 0; i < MIN(pages, 6); i++)
    {
      NSRect sheet = NSMakeRect(130 + i, 540 - 3 * i, 56, 34);

      [[NSColor whiteColor] set];
      NSRectFill(sheet);
      [IMColor(0.4, 0.4, 0.4, 1) set];
      NSFrameRect(sheet);
    }
  if (pages > 0)
    {
      IMText([NSString stringWithFormat: @"%lu %@ printed", (unsigned long)pages,
                       pages == 1 ? @"page" : @"pages"],
             NSMakeRect(20, 546, 104, 28), 10, YES, IMColor(0.2, 0.17, 0.13, 1),
             NSLeftTextAlignment);
    }
}

- (int) partAt: (NSPoint)point
{
  for (int part = 0; part < PartCount; part++)
    {
      if (NSPointInRect(point, [self frameOfPart: part]))
        {
          return part;
        }
    }
  return PartNone;
}

- (int) altoKeyOfPart: (int)part
{
  switch (part - PartKey)
    {
      case 0: return IMAltoBlankTop();
      case 1: return IMAltoBlankMiddle();
      case 2: return IMAltoBlankBottom();
      case 3: return IMAltoLineFeed();
      default: return IMAltoLock();
    }
}

- (void) hold: (int)part down: (BOOL)down
{
  if (part < PartButton)
    {
      [emulation keysetKey: part down: down];
      [emulation playNoise: IMNoisePaddle];
    }
  else if (part < PartKey)
    {
      [emulation mouseButton: buttonCodes[part - PartButton] down: down];
      [emulation playNoise: IMNoiseButton];
    }
  else if (part < PartPower)
    {
      [emulation altoKey: [self altoKeyOfPart: part] down: down];
      [emulation playNoise: IMNoiseKey];
    }
  [self refresh];
  [self setNeedsDisplay: YES];
}

- (void) mouseDown: (NSEvent *)event
{
  pressing = [self partAt: [self convertPoint: [event locationInWindow] fromView: nil]];
  if (pressing != PartNone && pressing < PartPower)
    {
      [self hold: pressing down: YES];
    }
  [self setNeedsDisplay: YES];
}

- (void) mouseUp: (NSEvent *)event
{
  int part = pressing;
  BOOL inside = part == [self partAt: [self convertPoint: [event locationInWindow]
                                               fromView: nil]];

  pressing = PartNone;
  if (part != PartNone && part < PartPower)
    {
      [self hold: part down: NO];
    }
  else if (inside)
    {
      switch (part)
        {
          case PartPower:
            [emulation playNoise: IMNoisePower];
            [owner togglePower: self];
            break;
          case PartPause: [owner togglePause: self]; break;
          case PartAbort: [owner pressAbort: self]; break;
          case PartCamera: [owner saveScreenshot: self]; break;
          case PartPrinter: [owner savePrintedPages: self]; break;
          default: break;
        }
    }
  [self setNeedsDisplay: YES];
}

/* A right click keeps a paddle down, for chords with one pointer. */
- (void) rightMouseDown: (NSEvent *)event
{
  int part = [self partAt: [self convertPoint: [event locationInWindow] fromView: nil]];

  if (part >= PartPaddle && part < PartButton)
    {
      [self hold: part down: ([emulation keysetHeld] & (1u << part)) == 0];
    }
}
@end
