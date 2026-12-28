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
/* The whole desk, or as close to the screen as the view allows. */
- (IMFraming) framingForView: (NSSize)view close: (BOOL)close;
- (NSArray *) parts;
- (NSRect) patchOf: (NSString *)part;
- (NSString *) partAt: (NSPoint)point;
@end

NSRect IMRectFromArray(NSArray *four);
