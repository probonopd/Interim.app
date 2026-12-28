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
void IMWood(NSRect rect, BOOL flipped);
/* The pale enamel of the Alto's cabinet. */
void IMCabinet(NSRect rect, CGFloat radius, BOOL flipped);
/* A raised cap such as a key or button, sunk when down. */
void IMCap(NSRect rect, CGFloat radius, NSColor *color, BOOL down, BOOL flipped);
void IMLamp(NSPoint center, CGFloat radius, NSColor *color, BOOL lit);
void IMText(NSString *text, NSRect rect, CGFloat size, BOOL bold, NSColor *color,
            NSTextAlignment alignment);

/* A view of wood, for the backgrounds of windows. */
@interface IMWoodView : NSView
@end

/* A button that looks like a lit, glassy cap. */
@interface IMGlossButton : NSButton
@end
