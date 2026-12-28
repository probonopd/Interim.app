/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMScene.h"

NSRect IMRectFromArray(NSArray *a)
{
  if ([a count] != 4)
    {
      return NSZeroRect;
    }
  return NSMakeRect([[a objectAtIndex: 0] doubleValue], [[a objectAtIndex: 1] doubleValue],
                    [[a objectAtIndex: 2] doubleValue], [[a objectAtIndex: 3] doubleValue]);
}

@implementation IMScene
{
  NSDictionary *layout;
}

- (instancetype) initWithLayout: (NSDictionary *)l
{
  if ((self = [super init]) != nil)
    {
      layout = l;
      NSArray *size = [l objectForKey: @"size"];
      _size = NSMakeSize([[size objectAtIndex: 0] doubleValue],
                         [[size objectAtIndex: 1] doubleValue]);
    }
  return self;
}

- (NSRect) rect: (NSString *)name
{
  return IMRectFromArray([layout objectForKey: name]);
}

/* Centers the picture along one side, without showing past its edges. */
static CGFloat place(CGFloat view, CGFloat picture, CGFloat center)
{
  if (picture <= view)
    {
      return floor((view - picture) / 2);
    }
  return floor(MIN(0, MAX(view - picture, view / 2 - center)));
}

- (IMFraming) framingForView: (NSSize)view close: (BOOL)close
{
  /* Close up, a little of the hood stays round the screen. */
  NSRect screen = [self rect: @"screen"];
  NSRect wanted = close
    ? NSInsetRect(screen, -screen.size.height * 0.07, -screen.size.height * 0.07)
    : NSMakeRect(0, 0, _size.width, _size.height);
  IMFraming f;

  f.scale = MIN(view.width / wanted.size.width, view.height / wanted.size.height);
  f.origin.x = place(view.width, f.scale * _size.width, f.scale * NSMidX(wanted));
  f.origin.y = place(view.height, f.scale * _size.height, f.scale * NSMidY(wanted));
  return f;
}

- (NSArray *) parts
{
  return [[layout objectForKey: @"parts"] allKeys];
}

- (NSRect) patchOf: (NSString *)part
{
  return IMRectFromArray([[[layout objectForKey: @"parts"] objectForKey: part]
                           objectForKey: @"patch"]);
}

- (NSString *) partAt: (NSPoint)point
{
  NSString *found = nil;
  CGFloat nearest = 0;

  for (NSString *name in [self parts])
    {
      NSRect hit = IMRectFromArray([[[layout objectForKey: @"parts"] objectForKey: name]
                                     objectForKey: @"hit"]);
      CGFloat dx = point.x - NSMidX(hit), dy = point.y - NSMidY(hit);

      if (NSPointInRect(point, hit) && (found == nil || dx * dx + dy * dy < nearest))
        {
          found = name;
          nearest = dx * dx + dy * dy;
        }
    }
  return found;
}
@end
