/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>

/*
 * The materials of the app's windows, all drawn here: wood, paper, painted
 * metal, glossy caps and lamps.  They draw into the focused view, in views
 * that are flipped or not.
 */
static inline NSColor *IMColor(CGFloat r, CGFloat g, CGFloat b, CGFloat a)
{
  return [NSColor colorWithCalibratedRed: r green: g blue: b alpha: a];
}

NSBezierPath *IMRounded(NSRect rect, CGFloat radius);
/* A gradient that runs from the top of the screen to the bottom. */
void IMShade(NSBezierPath *path, NSColor *top, NSColor *bottom, BOOL flipped);
/* A picture of Art/ whose size in points is its size in pixels. */
NSImage *IMPicture(NSString *name);
/* The rectangle that tools/render-art.py noted under "key" of "cartridge". */
NSRect IMCartridgeLabel(void);
void IMWood(NSRect rect, BOOL flipped);
void IMText(NSString *text, NSRect rect, CGFloat size, BOOL bold, NSColor *color,
            NSTextAlignment alignment);

/* A view of wood, for the backgrounds of windows. */
@interface IMWoodView : NSView
@end

/* A button that looks like a lit, glassy cap. */
@interface IMGlossButton : NSButton
@end
