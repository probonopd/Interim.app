/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>

/* What the app draws itself. */
static inline NSColor *IMColor(CGFloat r, CGFloat g, CGFloat b, CGFloat a)
{
  return [NSColor colorWithCalibratedRed: r green: g blue: b alpha: a];
}

/* A gradient that runs from the top of the screen to the bottom. */
void IMShade(NSBezierPath *path, NSColor *top, NSColor *bottom, BOOL flipped);
/* A picture of Art/ whose size in points is its size in pixels. */
NSImage *IMPicture(NSString *name);
/* The rectangle that tools/render-art.py noted under "key" of "cartridge". */
NSRect IMCartridgeLabel(void);
void IMText(NSString *text, NSRect rect, CGFloat size, BOOL bold, NSColor *color,
            NSTextAlignment alignment);
