/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMScene.h"
#import "IMEmulation.h"

NSRect IMRectBetween(NSRect a, NSRect b, CGFloat e)
{
  CGFloat w = a.size.width * pow(b.size.width / a.size.width, e);
  CGFloat h = a.size.height * pow(b.size.height / a.size.height, e);

  return NSMakeRect(NSMidX(a) + (NSMidX(b) - NSMidX(a)) * e - w / 2,
                    NSMidY(a) + (NSMidY(b) - NSMidY(a)) * e - h / 2, w, h);
}

IMFraming IMFramingBetween(IMFraming a, IMFraming b, CGFloat e, NSRect held)
{
  NSRect now = IMRectBetween(IMFramed(a, held), IMFramed(b, held), e);
  CGFloat scale = now.size.width / held.size.width;

  return (IMFraming){ scale, NSMakePoint(now.origin.x - scale * held.origin.x,
                                         now.origin.y - scale * held.origin.y) };
}

CGFloat IMEase(CGFloat t)
{
  return t * t * t * (t * (6 * t - 15) + 10);
}

NSRect IMRectFromArray(NSArray *a)
{
  if ([a count] != 4)
    {
      return NSZeroRect;
    }
  return NSMakeRect([[a objectAtIndex: 0] doubleValue], [[a objectAtIndex: 1] doubleValue],
                    [[a objectAtIndex: 2] doubleValue], [[a objectAtIndex: 3] doubleValue]);
}

NSString *IMPartDescription(NSString *part)
{
  NSDictionary *told = @{
    @"mouse:red": @"RED mouse button: a left click on the Alto's screen",
    @"mouse:yellow": @"YELLOW mouse button: a middle or Alt click",
    @"mouse:blue": @"BLUE mouse button: a right click",
    @"drive:power": @"LOAD / RUN: start or stop the Alto",
    @"drive:white": @"PAUSE: stop the Alto for a while, or go on",
    @"drive:yellow": @"ABORT: stop the running program. The lamp shows reading",
    @"drive:orange": @"PHOTO: save a screenshot. The lamp shows writing",
    @"drive:red": @"PRINT: save the printed pages as PDF. The lamp shows seeking",
    @"monitor": @"Click to look closer, or back (Command-L)",
    @"cartridges": @"Disks: choose another demo",
    @"key:esc": @"ESC key", @"key:tab": @"TAB key", @"key:return": @"RETURN key",
    @"key:bs": @"BS key: erase the last character", @"key:del": @"DEL key",
    @"key:space": @"Space bar", @"key:arrow": @"Arrow key",
    @"key:lf": @"LF key: line feed", @"key:lock": @"LOCK key",
    @"key:ctrl": @"CTRL key", @"key:shift": @"Left SHIFT key",
    @"key:rshift": @"Right SHIFT key", @"key:top": @"Top blank key",
    @"key:middle": @"Middle blank key",
    @"key:bottom": @"Bottom blank key, which programmers called Swat" };
  NSString *text = [told objectForKey: part];
  NSRange colon = [part rangeOfString: @":"];
  NSString *name = colon.location == NSNotFound
    ? part : [part substringFromIndex: NSMaxRange(colon)];

  if (text == nil && [part hasPrefix: @"keyset:"])
    {
      text = [NSString stringWithFormat:
        @"Keyset key %d of 5: pressed together, they type chords", [name intValue] + 1];
    }
  if (text == nil)
    {
      text = [NSString stringWithFormat: @"%@ key", [name uppercaseString]];
    }
  if ([part hasPrefix: @"key"] || [part hasPrefix: @"mouse:"])
    {
      text = [text stringByAppendingString: @". Right-click here to hold it down"];
    }
  return text;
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
      return (view - picture) / 2;
    }
  return MIN(0, MAX(view - picture, view / 2 - center));
}

- (IMFraming) framingForView: (NSSize)view close: (BOOL)close whole: (BOOL)whole
{
  NSRect screen = [self rect: @"screen"];
  NSPoint center = NSMakePoint(_size.width / 2, _size.height / 2);
  IMFraming f;

  if (close)
    {
      CGFloat multiple = MIN(view.width / IM_ALTO_WIDTH, view.height / IM_ALTO_HEIGHT);

      if (whole && multiple >= 1)
        {
          multiple = floor(multiple);
        }
      f.scale = multiple * IM_ALTO_HEIGHT / screen.size.height;
      center = NSMakePoint(NSMidX(screen), NSMidY(screen));
    }
  else
    {
      f.scale = MIN(view.width / _size.width, view.height / _size.height);
    }
  f.origin.x = place(view.width, f.scale * _size.width, f.scale * center.x);
  f.origin.y = place(view.height, f.scale * _size.height, f.scale * center.y);
  if (!close)
    {
      /* A picture at rest is sharpest on whole points; close up the screen's
         rectangle is rounded by the view. */
      f.origin.x = round(f.origin.x);
      f.origin.y = round(f.origin.y);
    }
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

- (NSArray *) outlineOf: (NSString *)part
{
  return [[[layout objectForKey: @"parts"] objectForKey: part] objectForKey: @"outline"];
}

- (NSRect) hitOf: (NSString *)part
{
  return IMRectFromArray([[[layout objectForKey: @"parts"] objectForKey: part]
                           objectForKey: @"hit"]);
}

- (NSString *) partAt: (NSPoint)point
{
  NSString *found = nil;
  CGFloat nearest = 0;

  for (NSString *name in [self parts])
    {
      NSRect hit = [self hitOf: name];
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
