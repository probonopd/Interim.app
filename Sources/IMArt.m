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

NSImage *IMPicture(NSString *name)
{
  NSString *path = [[[NSBundle mainBundle] resourcePath]
    stringByAppendingPathComponent: [@"Art" stringByAppendingPathComponent: name]];
  NSImage *image = [[NSImage alloc] initWithContentsOfFile: path];
  NSImageRep *rep = [[image representations] firstObject];

  [image setSize: NSMakeSize([rep pixelsWide], [rep pixelsHigh])];
  return image;
}

NSRect IMCartridgeLabel(void)
{
  NSData *data = [NSData dataWithContentsOfFile:
    [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent: @"Art/layout.json"]];
  NSDictionary *layout = data == nil ? nil
    : [NSJSONSerialization JSONObjectWithData: data options: 0 error: NULL];
  NSDictionary *cartridge = [layout objectForKey: @"cartridge"];
  NSArray *label = [cartridge objectForKey: @"label"];
  NSArray *size = [cartridge objectForKey: @"size"];

  if (label == nil)
    {
      return NSZeroRect;
    }
  /* As fractions of the cartridge's picture, from its top left. */
  CGFloat w = [[size objectAtIndex: 0] doubleValue];
  CGFloat h = [[size objectAtIndex: 1] doubleValue];
  return NSMakeRect([[label objectAtIndex: 0] doubleValue] / w,
                    [[label objectAtIndex: 1] doubleValue] / h,
                    [[label objectAtIndex: 2] doubleValue] / w,
                    [[label objectAtIndex: 3] doubleValue] / h);
}

void IMWood(NSRect rect, BOOL flipped)
{
  static NSImage *tile;

  if (tile == nil)
    {
      tile = IMPicture(@"wood.jpg");
    }
  /* Half size, so that the grain is fine. */
  CGFloat w = MAX(64, [tile size].width / 2), h = MAX(20, [tile size].height / 2);

  [NSGraphicsContext saveGraphicsState];
  NSRectClip(rect);
  for (CGFloat x = floor(NSMinX(rect) / w) * w; x < NSMaxX(rect); x += w)
    {
      for (CGFloat y = floor(NSMinY(rect) / h) * h; y < NSMaxY(rect); y += h)
        {
          [tile drawInRect: NSMakeRect(x, y, w, h)
                  fromRect: NSZeroRect
                 operation: NSCompositeSourceOver
                  fraction: 1
            respectFlipped: YES
                     hints: nil];
        }
    }
  [NSGraphicsContext restoreGraphicsState];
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
  NSColor *top = [color blendedColorWithFraction: down ? 0.05 : 0.45
                                         ofColor: [NSColor whiteColor]];
  NSRect line = NSOffsetRect(NSInsetRect(cap, 4, floor((cap.size.height - 18) / 2)),
                             0, down ? (flipped ? 1 : -1) : 0);

  IMShade(IMRounded(cap, cap.size.height / 2), top, color, flipped);
  [IMColor(0.05, 0.15, 0.35, 0.9) set];
  [IMRounded(cap, cap.size.height / 2) stroke];
  IMText([self title], line, 13, YES, [NSColor whiteColor], NSCenterTextAlignment);
}
@end
