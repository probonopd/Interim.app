/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMLauncher.h"
#import "IMArt.h"
#import "IMHelpText.h"
#import "IMShelfView.h"
#import "IMViews.h"

/* The page of the manual, in cream. */
@interface IMPaperView : NSView
@end

@implementation IMPaperView
- (void) drawRect: (NSRect)dirty
{
  [IMColor(0.97, 0.95, 0.89, 1) set];
  NSRectFill([self bounds]);
  [IMColor(0.82, 0.3, 0.25, 0.5) set];
  NSRectFill(NSMakeRect(9, 0, 1, [self bounds].size.height));
}
@end

@interface IMLauncher () <NSTextFieldDelegate>
@end

@implementation IMLauncher
{
  IMCatalogue *catalogue;
  NSWindow *window;
  NSSearchField *search;
  NSPopUpButton *filter;
  IMShelfView *shelf;
  NSTextField *name;
  NSTextField *summary;
  NSImageView *picture;
  NSTextView *help;
  NSButton *startButton;
  NSMutableArray *shown;
}

enum { Width = 960, Height = 640, ListWidth = 376, PictureWidth = 150,
       PictureHeight = 200 };


- (instancetype) initWithCatalogue: (IMCatalogue *)c
{
  if ((self = [super init]) != nil)
    {
      catalogue = c;
      shown = [NSMutableArray array];
    }
  return self;
}

- (void) build
{
  CGFloat x, y, w;
  NSView *view;
  NSScrollView *scroll;

  window = IMWindow(NSMakeSize(Width, Height), @"Interim",
    NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
    | NSResizableWindowMask);
  [window setContentMinSize: NSMakeSize(760, 460)];
  [window setContentView: [[IMWoodView alloc]
    initWithFrame: NSMakeRect(0, 0, Width, Height)]];
  view = [window contentView];
  [view setAutoresizesSubviews: YES];

  y = Height - IM_TOP_MARGIN - IM_FIELD_HEIGHT;
  search = [[NSSearchField alloc] initWithFrame:
    NSMakeRect(IM_SIDE_MARGIN, y, ListWidth, IM_FIELD_HEIGHT)];
  [search setTarget: self];
  [search setAction: @selector(filter:)];
  [search setDelegate: self];
  [search setAutoresizingMask: NSViewMinYMargin];
  [view addSubview: search];
  y -= IM_SPACE_8 + IM_FIELD_HEIGHT;
  filter = [[NSPopUpButton alloc] initWithFrame:
    NSMakeRect(IM_SIDE_MARGIN, y, ListWidth, IM_FIELD_HEIGHT) pullsDown: NO];
  [filter addItemsWithTitles: @[ @"Highlights", @"All Demos", @"Rooms of Several Altos" ]];
  NSMutableSet *topics = [NSMutableSet set];
  for (IMDemo *demo in [catalogue demos])
    {
      [topics addObjectsFromArray: demo.topics];
    }
  for (NSString *topic in [[topics allObjects] sortedArrayUsingSelector: @selector(compare:)])
    {
      [filter addItemWithTitle: [topic capitalizedString]];
      [[filter lastItem] setRepresentedObject: topic];
    }
  [filter setTarget: self];
  [filter setAction: @selector(filter:)];
  [filter setAutoresizingMask: NSViewMinYMargin];
  [view addSubview: filter];

  y -= IM_SPACE_12;
  scroll = [[NSScrollView alloc] initWithFrame:
    NSMakeRect(IM_SIDE_MARGIN, IM_BOTTOM_MARGIN, ListWidth, y - IM_BOTTOM_MARGIN)];
  [scroll setHasVerticalScroller: YES];
  [scroll setBorderType: NSBezelBorder];
  [scroll setAutoresizingMask: NSViewHeightSizable];
  shelf = [[IMShelfView alloc] initWithFrame: [[scroll contentView] bounds]];
  __weak IMLauncher *weak = self;
  shelf.selectionChanged = ^{ [weak showDetails]; };
  shelf.opened = ^{ [weak startChosen: nil]; };
  [scroll setDocumentView: shelf];
  [view addSubview: scroll];
  [[NSNotificationCenter defaultCenter] addObserver: self
    selector: @selector(resized:) name: NSWindowDidResizeNotification
    object: window];

  x = IM_SIDE_MARGIN + ListWidth + IM_SPACE_20;
  w = Width - x - IM_SIDE_MARGIN;
  IMPaperView *paper = [[IMPaperView alloc] initWithFrame:
    NSMakeRect(x - IM_SPACE_12, IM_BOTTOM_MARGIN - IM_SPACE_8,
               w + 2 * IM_SPACE_12, Height - IM_BOTTOM_MARGIN)];
  [paper setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  [view addSubview: paper];
  y = Height - IM_TOP_MARGIN - 24;
  name = IMLabel(view, NSMakeRect(x, y, w - PictureWidth - IM_SPACE_16, 24), @"");
  [name setFont: [NSFont boldSystemFontOfSize: 17]];
  [name setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];
  summary = IMLabel(view,
    NSMakeRect(x, Height - IM_TOP_MARGIN - PictureHeight,
               w - PictureWidth - IM_SPACE_16, PictureHeight - 24 - IM_SPACE_8), @"");
  [summary setAutoresizingMask: NSViewWidthSizable | NSViewMinYMargin];
  picture = [[NSImageView alloc] initWithFrame:
    NSMakeRect(Width - IM_SIDE_MARGIN - PictureWidth,
               Height - IM_TOP_MARGIN - PictureHeight, PictureWidth, PictureHeight)];
  [picture setImageScaling: NSImageScaleProportionallyUpOrDown];
  [picture setAutoresizingMask: NSViewMinXMargin | NSViewMinYMargin];
  [view addSubview: picture];

  CGFloat helpTop = Height - IM_TOP_MARGIN - PictureHeight - IM_SPACE_12;
  CGFloat helpBottom = IM_BOTTOM_MARGIN + IM_BUTTON_HEIGHT + IM_SPACE_16;
  scroll = [[NSScrollView alloc] initWithFrame:
    NSMakeRect(x, helpBottom, w, helpTop - helpBottom)];
  [scroll setHasVerticalScroller: YES];
  [scroll setBorderType: NSBezelBorder];
  [scroll setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  help = [[NSTextView alloc] initWithFrame: [[scroll contentView] bounds]];
  [help setEditable: NO];
  [help setVerticallyResizable: YES];
  [help setHorizontallyResizable: NO];
  [help setAutoresizingMask: NSViewWidthSizable];
  [help setMaxSize: NSMakeSize(1e7, 1e7)];
  [[help textContainer] setWidthTracksTextView: YES];
  [help setBackgroundColor: IMColor(1, 0.99, 0.95, 1)];
  [help setTextContainerInset: NSMakeSize(IM_SPACE_8, IM_SPACE_8)];
  [scroll setDocumentView: help];
  [view addSubview: scroll];

  startButton = [[IMGlossButton alloc] initWithFrame:
    NSMakeRect(Width - IM_SIDE_MARGIN - 140, IM_BOTTOM_MARGIN - 4, 140, 32)];
  [startButton setTitle: @"Load Disk"];
  [startButton setTarget: self];
  [startButton setAction: @selector(startChosen:)];
  [view addSubview: startButton];
  [startButton setKeyEquivalent: @"\r"];
  [startButton setAutoresizingMask: NSViewMinXMargin];

  [self filter: nil];
}

- (void) controlTextDidChange: (NSNotification *)note
{
  [self filter: nil];
}

- (BOOL) demo: (IMDemo *)demo matches: (NSString *)words
{
  if ([words length] == 0)
    {
      return YES;
    }
  for (NSString *text in @[ demo.name ?: @"", demo.summary ?: @"" ])
    {
      if ([text rangeOfString: words options: NSCaseInsensitiveSearch].location
          != NSNotFound)
        {
          return YES;
        }
    }
  return NO;
}

- (void) filter: (id)sender
{
  NSString *words = [search stringValue];
  NSInteger kind = [filter indexOfSelectedItem];
  NSString *topic = [[filter selectedItem] representedObject];
  IMDemo *chosen = [self selectedDemo];

  [shown removeAllObjects];
  for (IMDemo *demo in [catalogue demos])
    {
      /* A search looks at all demos, as upstream's lobby does. */
      BOOL wanted = [words length] > 0 ? [self demo: demo matches: words]
        : kind == 0 ? demo.featured
        : kind == 2 ? demo.room
        : topic != nil ? [demo.topics containsObject: topic] : YES;

      if (wanted)
        {
          [shown addObject: demo];
        }
    }
  [shelf setDemos: shown];
  [self select: [shown containsObject: chosen] ? chosen : [shown firstObject]];
}

- (void) resized: (NSNotification *)note
{
  IMDemo *chosen = [self selectedDemo];

  [shelf arrange];
  [shelf select: chosen];
}

- (IMDemo *) selectedDemo
{
  return [shelf selectedDemo];
}

- (void) select: (IMDemo *)demo
{
  if (demo != nil && ![shown containsObject: demo])
    {
      /* A demo that the filter hides: show all of them. */
      [search setStringValue: @""];
      [filter selectItemAtIndex: 1];
      [self filter: nil];
    }
  [shelf select: demo];
}

- (void) showDetails
{
  IMDemo *demo = [self selectedDemo];

  [name setStringValue: demo.name ?: @""];
  [summary setStringValue: demo.summary ?: @""];
  [picture setImage: demo.screenshot == nil ? nil
    : [[NSImage alloc] initWithContentsOfFile: demo.screenshot]];
  NSString *html = demo == nil ? nil : [catalogue helpHTMLForDemo: demo];
  [[help textStorage] setAttributedString:
    html != nil ? IMHelpText(html) : [[NSAttributedString alloc] initWithString: @""]];
  [help scrollRangeToVisible: NSMakeRange(0, 0)];
  [startButton setEnabled: demo != nil];
}

- (void) startChosen: (id)sender
{
  IMDemo *demo = [self selectedDemo];

  if (demo != nil && _start != nil)
    {
      _start(demo);
    }
}

- (void) show: (id)sender
{
  if (window == nil)
    {
      [self build];
    }
  [window makeKeyAndOrderFront: nil];
  [self resized: nil];
  [window makeFirstResponder: shelf];
}
@end
