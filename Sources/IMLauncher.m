/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMLauncher.h"
#import "IMHelpText.h"
#import "IMViews.h"

@interface IMLauncher () <NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate>
@end

@implementation IMLauncher
{
  IMCatalogue *catalogue;
  NSWindow *window;
  NSSearchField *search;
  NSPopUpButton *filter;
  NSTableView *table;
  NSTextField *name;
  NSTextField *summary;
  NSImageView *picture;
  NSTextView *help;
  NSButton *startButton;
  NSMutableArray *shown;
}

enum { Width = 860, Height = 600, ListWidth = 260, PictureWidth = 150,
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
  [window setContentMinSize: NSMakeSize(640, 420)];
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
  table = [[NSTableView alloc] initWithFrame: [[scroll contentView] bounds]];
  NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier: @"name"];
  [column setEditable: NO];
  [column setWidth: ListWidth - 20];
  [table addTableColumn: column];
  [table setHeaderView: nil];
  [table setDataSource: self];
  [table setDelegate: self];
  [table setTarget: self];
  [table setDoubleAction: @selector(startChosen:)];
  [scroll setDocumentView: table];
  [view addSubview: scroll];

  x = IM_SIDE_MARGIN + ListWidth + IM_SPACE_20;
  w = Width - x - IM_SIDE_MARGIN;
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
  [help setTextContainerInset: NSMakeSize(IM_SPACE_8, IM_SPACE_8)];
  [scroll setDocumentView: help];
  [view addSubview: scroll];

  startButton = IMButton(view,
    NSMakeRect(Width - IM_SIDE_MARGIN - IM_BUTTON_WIDTH, IM_BOTTOM_MARGIN,
               IM_BUTTON_WIDTH, IM_BUTTON_HEIGHT), @"Start", self,
    @selector(startChosen:));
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
  [table reloadData];
  [self select: [shown containsObject: chosen] ? chosen : [shown firstObject]];
}

- (NSInteger) numberOfRowsInTableView: (NSTableView *)t
{
  return [shown count];
}

- (id) tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c
             row: (NSInteger)row
{
  return [[shown objectAtIndex: row] name];
}

- (void) tableViewSelectionDidChange: (NSNotification *)note
{
  [self showDetails];
}

- (IMDemo *) selectedDemo
{
  NSInteger row = [table selectedRow];

  return row >= 0 && row < (NSInteger)[shown count] ? [shown objectAtIndex: row] : nil;
}

- (void) select: (IMDemo *)demo
{
  NSUInteger row = demo == nil ? NSNotFound : [shown indexOfObject: demo];

  if (demo != nil && row == NSNotFound)
    {
      /* A demo that the filter hides: show all of them. */
      [search setStringValue: @""];
      [filter selectItemAtIndex: 1];
      [self filter: nil];
      row = [shown indexOfObject: demo];
    }

  if (row == NSNotFound)
    {
      [table deselectAll: nil];
    }
  else
    {
      [table selectRowIndexes: [NSIndexSet indexSetWithIndex: row]
         byExtendingSelection: NO];
      [table scrollRowToVisible: row];
    }
  [self showDetails];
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
  [window makeFirstResponder: table];
}
@end
