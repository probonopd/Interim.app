/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMArt.h"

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
