/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>

/* Where a picture lies in a view whose origin is at the top left. */
typedef struct {
  CGFloat scale;
  NSPoint origin;
} IMFraming;

static inline NSRect IMFramed(IMFraming f, NSRect r)
{
  return NSMakeRect(f.origin.x + f.scale * r.origin.x, f.origin.y + f.scale * r.origin.y,
                    f.scale * r.size.width, f.scale * r.size.height);
}

/* Between two framings, "e" from 0 to 1.  The size changes by a steady
   factor and the center of "held" moves in a straight line, which the eye
   takes for an even movement. */
IMFraming IMFramingBetween(IMFraming a, IMFraming b, CGFloat e, NSRect held);
/* The same for two rectangles. */
NSRect IMRectBetween(NSRect a, NSRect b, CGFloat e);
/* Eases in and out, with no jerk at either end. */
CGFloat IMEase(CGFloat t);

/*
 * What tools/render-art.py wrote about its picture of the desk: where the
 * screen, the monitor and the things to press are, in points of the picture
 * from its top left.
 */
@interface IMScene : NSObject
- (instancetype) initWithLayout: (NSDictionary *)layout;
@property (readonly) NSSize size;
/* A rectangle of the layout, such as "screen". */
- (NSRect) rect: (NSString *)name;
/* The whole desk, or so close that the screen fills the view.  "whole" then
   only comes as close as a whole multiple of the Alto's 606 by 808 points. */
- (IMFraming) framingForView: (NSSize)view close: (BOOL)close whole: (BOOL)whole;
- (NSArray *) parts;
- (NSRect) patchOf: (NSString *)part;
/* The polygon, as x and y in turn, that a pressed part is drawn inside, or
   nil when its patch holds nothing else. */
- (NSArray *) outlineOf: (NSString *)part;
/* Where a part can be clicked. */
- (NSRect) hitOf: (NSString *)part;
- (NSString *) partAt: (NSPoint)point;
@end

NSRect IMRectFromArray(NSArray *four);
/* What a thing on the desk is and does, for its tooltip. */
NSString *IMPartDescription(NSString *part);
