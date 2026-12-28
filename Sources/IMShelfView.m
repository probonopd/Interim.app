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

/* A disk cartridge standing on the shelf, a picture stuck on its label. */
- (void) drawCartridge: (IMDemo *)demo in: (NSRect)cell selected: (BOOL)selected
{
  static NSImage *white, *old;
  static NSRect place;

  if (white == nil)
    {
      white = IMPicture(@"cartridge.png");
      old = IMPicture(@"cartridge-old.png");
      place = IMCartridgeLabel();
    }
  NSRect pack = NSMakeRect(NSMidX(cell) - Packet / 2, NSMinY(cell) + 14, Packet,
                           floor(Packet * 0.95));
  if (selected)
    {
      /* It is pulled out of the shelf. */
      pack = NSInsetRect(pack, -5, -5);
      pack.origin.y -= 4;
    }
  [(([demo.identifier hash] % 3) == 0 ? old : white) drawInRect: pack
    fromRect: NSZeroRect operation: NSCompositeSourceOver fraction: 1
    respectFlipped: YES hints: nil];

  NSRect label = NSMakeRect(pack.origin.x + place.origin.x * pack.size.width,
                            pack.origin.y + place.origin.y * pack.size.height,
                            place.size.width * pack.size.width,
                            place.size.height * pack.size.height);
  NSImage *picture = [self pictureOf: demo];
  NSRect art = NSInsetRect(label, 3, 3);

  if (picture != nil)
    {
      NSSize size = [picture size];
      /* The top of the picture, as much as fills the label. */
      CGFloat height = MIN(size.height, floor(size.width * art.size.height / art.size.width));

      [picture drawInRect: art
                 fromRect: NSMakeRect(0, size.height - height, size.width, height)
                operation: NSCompositeSourceOver
                 fraction: 1
           respectFlipped: YES
                    hints: nil];
    }
  else
    {
      IMText(demo.room ? @"Room" : @"Alto", NSInsetRect(art, 0, art.size.height / 3), 14,
             YES, IMColor(0.2, 0.17, 0.14, 1), NSCenterTextAlignment);
    }
}

- (void) drawRect: (NSRect)dirty
{
  IMWood(dirty, YES);
  /* The dark back of the shelves. */
  [IMColor(0.05, 0.02, 0, 0.45) set];
  NSRectFillUsingOperation(dirty, NSCompositeSourceOver);

  NSUInteger rows = ceil([self bounds].size.height / ItemHeight);
  for (NSUInteger row = 0; row < rows; row++)
    {
      NSRect plank = NSMakeRect(0, row * ItemHeight + ItemHeight - 40,
                                [self bounds].size.width, 40);

      /* The shadow under the plank above, then the plank. */
      IMShade([NSBezierPath bezierPathWithRect:
                 NSMakeRect(0, row * ItemHeight, plank.size.width, 40)],
              IMColor(0, 0, 0, 0.5), IMColor(0, 0, 0, 0), YES);
      IMWood(plank, YES);
      IMShade([NSBezierPath bezierPathWithRect: plank], IMColor(1, 0.85, 0.6, 0.25),
              IMColor(0, 0, 0, 0.45), YES);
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
      [(i == chosen ? IMColor(1, 0.92, 0.45, 1) : IMColor(0.91, 0.88, 0.79, 0.95)) set];
      NSRectFillUsingOperation(tape, NSCompositeSourceOver);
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
