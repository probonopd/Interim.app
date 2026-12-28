/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMShelfView.h"
#import "IMArt.h"

enum { ItemWidth = 118, ItemHeight = 152, Packet = 98 };

@implementation IMShelfView
{
  NSUInteger chosen;
  NSMutableDictionary *pictures;
}

- (instancetype) initWithFrame: (NSRect)frame
{
  if ((self = [super initWithFrame: frame]) != nil)
    {
      chosen = NSNotFound;
      _demos = @[];
      pictures = [NSMutableDictionary dictionary];
    }
  return self;
}

- (BOOL) isFlipped
{
  return YES;
}

- (BOOL) isOpaque
{
  return YES;
}

- (BOOL) acceptsFirstResponder
{
  return YES;
}

- (NSUInteger) columns
{
  return MAX(1, (NSUInteger)([self bounds].size.width / ItemWidth));
}

- (NSRect) frameOfItem: (NSUInteger)item
{
  NSUInteger columns = [self columns];
  CGFloat left = floor(([self bounds].size.width - columns * ItemWidth) / 2);

  return NSMakeRect(left + (item % columns) * ItemWidth,
                    (item / columns) * ItemHeight, ItemWidth, ItemHeight);
}

- (NSUInteger) itemAtPoint: (NSPoint)point
{
  for (NSUInteger i = 0; i < [_demos count]; i++)
    {
      if (NSPointInRect(point, [self frameOfItem: i]))
        {
          return i;
        }
    }
  return NSNotFound;
}

- (void) arrange
{
  NSSize visible = [[self superview] bounds].size;
  NSUInteger columns = MAX(1, (NSUInteger)(visible.width / ItemWidth));
  NSUInteger rows = ([_demos count] + columns - 1) / columns;

  [self setFrameSize: NSMakeSize(visible.width,
                                 MAX(visible.height, rows * ItemHeight))];
  [self setNeedsDisplay: YES];
}

- (void) setDemos: (NSArray *)demos
{
  _demos = [demos copy];
  chosen = NSNotFound;
  [self arrange];
}

- (IMDemo *) selectedDemo
{
  return chosen < [_demos count] ? [_demos objectAtIndex: chosen] : nil;
}

- (void) choose: (NSUInteger)item
{
  chosen = item;
  if (item < [_demos count])
    {
      [self scrollRectToVisible: [self frameOfItem: item]];
    }
  [self setNeedsDisplay: YES];
  if (_selectionChanged != nil)
    {
      _selectionChanged();
    }
}

- (void) select: (IMDemo *)demo
{
  [self choose: demo == nil ? NSNotFound : [_demos indexOfObject: demo]];
}

- (NSImage *) pictureOf: (IMDemo *)demo
{
  if (demo.screenshot == nil)
    {
      return nil;
    }
  NSImage *picture = [pictures objectForKey: demo.screenshot];

  if (picture == nil)
    {
      picture = [[NSImage alloc] initWithContentsOfFile: demo.screenshot];
      if (picture != nil)
        {
          [pictures setObject: picture forKey: demo.screenshot];
        }
    }
  return picture;
}

/* A disk cartridge: a thick square of plastic with a paper label. */
- (void) drawCartridge: (IMDemo *)demo in: (NSRect)cell selected: (BOOL)selected
{
  static const CGFloat hues[] = { 0.0, 0.08, 0.13, 0.33, 0.55, 0.62, 0.78 };
  NSColor *color = [NSColor colorWithCalibratedHue: hues[[demo.identifier hash] % 7]
                                        saturation: 0.6 brightness: 0.68 alpha: 1];
  NSRect pack = NSMakeRect(NSMidX(cell) - Packet / 2, NSMinY(cell) + 12, Packet, Packet);

  if (selected)
    {
      /* It is pulled out of the shelf, in a halo. */
      pack.origin.y -= 6;
      for (int i = 7; i > 0; i -= 2)
        {
          [IMColor(1, 0.93, 0.5, 0.2) set];
          [IMRounded(NSInsetRect(pack, -i, -i), 9 + i) fill];
        }
    }
  [IMColor(0, 0, 0, 0.35) set];
  [IMRounded(NSOffsetRect(pack, 4, 3), 9) fill];
  IMShade(IMRounded(pack, 9),
          [color blendedColorWithFraction: 0.25 ofColor: [NSColor whiteColor]],
          [color blendedColorWithFraction: 0.3 ofColor: [NSColor blackColor]], YES);
  [IMColor(1, 1, 1, 0.35) set];
  [IMRounded(NSInsetRect(pack, 2, 2), 7) stroke];

  NSRect label = NSInsetRect(pack, 11, 9);

  label.size.height -= 10;
  [IMColor(0.96, 0.94, 0.88, 1) set];
  [IMRounded(label, 3) fill];
  NSImage *picture = [self pictureOf: demo];
  NSRect art = NSInsetRect(label, 3, 3);
  if (picture != nil)
    {
      NSSize size = [picture size];
      CGFloat scale = MIN(art.size.width / size.width, art.size.height / size.height);
      NSSize fit = NSMakeSize(floor(size.width * scale), floor(size.height * scale));

      [picture drawInRect: NSMakeRect(floor(NSMidX(art) - fit.width / 2),
                                      floor(NSMidY(art) - fit.height / 2),
                                      fit.width, fit.height)
                 fromRect: NSZeroRect
                operation: NSCompositeSourceOver
                 fraction: 1
           respectFlipped: YES
                    hints: nil];
    }
  else
    {
      IMText(demo.room ? @"Room" : @"Alto", NSOffsetRect(art, 0, 20), 15, YES,
             IMColor(0.3, 0.25, 0.2, 1), NSCenterTextAlignment);
    }
  /* The grip at the bottom edge. */
  for (int i = 0; i < 9; i++)
    {
      [IMColor(0, 0, 0, 0.35) set];
      NSRectFillUsingOperation(NSMakeRect(NSMidX(pack) - 27 + i * 6,
                                          NSMaxY(pack) - 14, 3, 8),
                               NSCompositeSourceOver);
    }
}

- (void) drawRect: (NSRect)dirty
{
  IMWood(dirty, YES);
  /* The dark back of the shelves. */
  [IMColor(0.08, 0.03, 0, 0.35) set];
  NSRectFillUsingOperation(dirty, NSCompositeSourceOver);

  NSUInteger rows = ceil([self bounds].size.height / ItemHeight);
  for (NSUInteger row = 0; row < rows; row++)
    {
      NSRect plank = NSMakeRect(0, row * ItemHeight + ItemHeight - 40,
                                [self bounds].size.width, 40);

      IMWood(plank, YES);
      IMShade([NSBezierPath bezierPathWithRect: plank], IMColor(1, 0.85, 0.6, 0.35),
              IMColor(0, 0, 0, 0.45), YES);
      [IMColor(1, 0.9, 0.7, 0.7) set];
      NSRectFillUsingOperation(NSMakeRect(0, plank.origin.y, plank.size.width, 1),
                               NSCompositeSourceOver);
    }
  for (NSUInteger i = 0; i < [_demos count]; i++)
    {
      NSRect cell = [self frameOfItem: i];

      if (!NSIntersectsRect(cell, dirty))
        {
          continue;
        }
      IMDemo *demo = [_demos objectAtIndex: i];
      [self drawCartridge: demo in: cell selected: i == chosen];
      /* The name, on a strip of tape on the plank. */
      NSRect tape = NSMakeRect(cell.origin.x + 5, NSMaxY(cell) - 36, ItemWidth - 10, 32);
      [(i == chosen ? IMColor(1, 0.92, 0.45, 1) : IMColor(0.94, 0.92, 0.85, 0.95)) set];
      [IMRounded(tape, 3) fill];
      IMText(demo.name, NSInsetRect(tape, 3, 1), 10, i == chosen,
             IMColor(0.12, 0.08, 0.05, 1), NSCenterTextAlignment);
    }
}

- (void) mouseDown: (NSEvent *)event
{
  NSPoint point = [self convertPoint: [event locationInWindow] fromView: nil];
  NSUInteger item = [self itemAtPoint: point];

  [[self window] makeFirstResponder: self];
  if (item == NSNotFound)
    {
      return;
    }
  [self choose: item];
  if ([event clickCount] == 2 && _opened != nil)
    {
      _opened();
    }
}

- (void) keyDown: (NSEvent *)event
{
  NSString *keys = [event charactersIgnoringModifiers];
  NSInteger count = [_demos count], columns = [self columns];
  NSInteger now = chosen == NSNotFound ? 0 : (NSInteger)chosen, step = 0;

  switch ([keys length] > 0 ? [keys characterAtIndex: 0] : 0)
    {
      case NSLeftArrowFunctionKey: step = -1; break;
      case NSRightArrowFunctionKey: step = 1; break;
      case NSUpArrowFunctionKey: step = -columns; break;
      case NSDownArrowFunctionKey: step = columns; break;
      default:
        [super keyDown: event];
        return;
    }
  if (now + step >= 0 && now + step < count)
    {
      [self choose: now + step];
    }
}
@end
