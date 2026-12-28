/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMArt.h"

NSBezierPath *IMRounded(NSRect rect, CGFloat radius)
{
  return [NSBezierPath bezierPathWithRoundedRect: rect
                                         xRadius: radius
                                         yRadius: radius];
}

void IMShade(NSBezierPath *path, NSColor *top, NSColor *bottom, BOOL flipped)
{
  NSGradient *gradient = [[NSGradient alloc] initWithStartingColor: top
                                                       endingColor: bottom];

  [gradient drawInBezierPath: path angle: flipped ? 90 : -90];
}

/* One tile of grain, made once: planks of slightly differing tone with wavy
   streaks along them.  A fixed generator keeps it the same on every run. */
static NSImage *IMGrain(void)
{
  static NSImage *tile;

  if (tile != nil)
    {
      return tile;
    }
  tile = [[NSImage alloc] initWithSize: NSMakeSize(512, 256)];
  [tile lockFocus];
  unsigned seed = 7;
  for (int plank = 0; plank < 4; plank++)
    {
      CGFloat y = plank * 64, tone = 0.02 * (plank % 3);

      [IMColor(0.42 + tone, 0.24 + tone, 0.12 + tone / 2, 1) set];
      NSRectFill(NSMakeRect(0, y, 512, 64));
      for (int i = 0; i < 26; i++)
        {
          seed = seed * 1103515245 + 12345;
          CGFloat at = y + 3 + (seed >> 16) % 58;
          CGFloat wave = 1 + (seed >> 8) % 4;
          NSBezierPath *streak = [NSBezierPath bezierPath];

          [streak moveToPoint: NSMakePoint(0, at)];
          [streak curveToPoint: NSMakePoint(512, at)
                 controlPoint1: NSMakePoint(170, at + wave)
                 controlPoint2: NSMakePoint(340, at - wave)];
          [streak setLineWidth: 0.6 + (seed % 3) * 0.5];
          [((seed & 1) != 0 ? IMColor(0.2, 0.09, 0.03, 0.35)
                            : IMColor(0.72, 0.5, 0.28, 0.22)) set];
          [streak stroke];
        }
      [IMColor(0.12, 0.05, 0.02, 0.8) set];
      NSRectFillUsingOperation(NSMakeRect(0, y, 512, 1), NSCompositeSourceOver);
    }
  [tile unlockFocus];
  return tile;
}

void IMWood(NSRect rect, BOOL flipped)
{
  NSImage *tile = IMGrain();

  [NSGraphicsContext saveGraphicsState];
  NSRectClip(rect);
  for (CGFloat x = floor(NSMinX(rect) / 512) * 512; x < NSMaxX(rect); x += 512)
    {
      for (CGFloat y = floor(NSMinY(rect) / 256) * 256; y < NSMaxY(rect); y += 256)
        {
          [tile drawInRect: NSMakeRect(x, y, 512, 256)
                  fromRect: NSZeroRect
                 operation: NSCompositeSourceOver
                  fraction: 1
            respectFlipped: YES
                     hints: nil];
        }
    }
  [NSGraphicsContext restoreGraphicsState];
}

void IMCabinet(NSRect rect, CGFloat radius, BOOL flipped)
{
  CGFloat down = flipped ? 1 : -1;

  /* A soft shadow of three faint layers, which every backend can draw. */
  for (int i = 3; i > 0; i--)
    {
      [IMColor(0, 0, 0, 0.12) set];
      [IMRounded(NSOffsetRect(NSInsetRect(rect, -i, -i), 0, down * 4), radius + i) fill];
    }
  IMShade(IMRounded(rect, radius), IMColor(0.93, 0.90, 0.81, 1),
          IMColor(0.74, 0.70, 0.60, 1), flipped);
  [IMColor(1, 1, 1, 0.6) set];
  [IMRounded(NSInsetRect(rect, 1.5, 1.5), radius - 1) stroke];
  [IMColor(0.35, 0.31, 0.24, 1) set];
  [IMRounded(rect, radius) stroke];
}

void IMCap(NSRect rect, CGFloat radius, NSColor *color, BOOL down, BOOL flipped)
{
  CGFloat sink = (flipped ? 1 : -1) * (down ? 1 : -2);
  NSRect cap = NSOffsetRect(rect, 0, down ? sink : 0);

  if (!down)
    {
      [IMColor(0, 0, 0, 0.35) set];
      [IMRounded(NSOffsetRect(rect, 0, -sink), radius) fill];
    }
  IMShade(IMRounded(cap, radius),
          [color blendedColorWithFraction: down ? 0.05 : 0.45 ofColor: [NSColor whiteColor]],
          [color blendedColorWithFraction: down ? 0.25 : 0.1 ofColor: [NSColor blackColor]],
          flipped);
  if (!down)
    {
      /* The glare on the upper half. */
      NSRect glare = NSInsetRect(cap, 3, 2);

      glare.size.height = floor(glare.size.height * 0.45);
      if (!flipped)
        {
          glare.origin.y = NSMaxY(cap) - 2 - glare.size.height;
        }
      IMShade(IMRounded(glare, MAX(1, radius - 3)), IMColor(1, 1, 1, 0.65),
              IMColor(1, 1, 1, 0.1), flipped);
    }
  [IMColor(0.1, 0.08, 0.06, 0.8) set];
  [IMRounded(cap, radius) stroke];
}

void IMLamp(NSPoint center, CGFloat radius, NSColor *color, BOOL lit)
{
  NSRect dot = NSMakeRect(center.x - radius, center.y - radius, 2 * radius, 2 * radius);

  if (lit)
    {
      [[color colorWithAlphaComponent: 0.3] set];
      [[NSBezierPath bezierPathWithOvalInRect: NSInsetRect(dot, -radius, -radius)] fill];
      [color set];
    }
  else
    {
      [[color blendedColorWithFraction: 0.75 ofColor: [NSColor blackColor]] set];
    }
  [[NSBezierPath bezierPathWithOvalInRect: dot] fill];
  [IMColor(1, 1, 1, lit ? 0.8 : 0.25) set];
  [[NSBezierPath bezierPathWithOvalInRect:
     NSInsetRect(dot, radius * 0.6, radius * 0.6)] fill];
}

void IMText(NSString *text, NSRect rect, CGFloat size, BOOL bold, NSColor *color,
            NSTextAlignment alignment)
{
  NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];

  [style setAlignment: alignment];
  [style setLineBreakMode: NSLineBreakByWordWrapping];
  [text drawInRect: rect withAttributes: @{
      NSFontAttributeName: bold ? [NSFont boldSystemFontOfSize: size]
                                : [NSFont systemFontOfSize: size],
      NSForegroundColorAttributeName: color,
      NSParagraphStyleAttributeName: style }];
}

@implementation IMWoodView
- (BOOL) isOpaque
{
  return YES;
}

- (void) drawRect: (NSRect)dirty
{
  IMWood(dirty, [self isFlipped]);
}
@end

@implementation IMGlossButton
- (void) drawRect: (NSRect)dirty
{
  BOOL flipped = [self isFlipped];
  BOOL down = [[self cell] isHighlighted];
  NSRect cap = NSInsetRect([self bounds], 2, 3);
  NSColor *color = [self isEnabled] ? IMColor(0.16, 0.45, 0.88, 1)
                                    : IMColor(0.55, 0.55, 0.55, 1);
  NSRect line = NSOffsetRect(NSInsetRect(cap, 4, floor((cap.size.height - 18) / 2)),
                             0, down ? (flipped ? 1 : -1) : 0);

  IMCap(cap, cap.size.height / 2, color, down, flipped);
  IMText([self title], line, 13, YES, [NSColor whiteColor], NSCenterTextAlignment);
}
@end
