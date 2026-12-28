/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMMachineWindow.h"
#import "IMArt.h"
#import "IMDeskView.h"
#import "IMKeyMap.h"
#import "IMPreferences.h"
#import "IMScreenView.h"
#import "IMViews.h"

/* The cabinet around each screen: its sides, and the chin with the name. */
enum { IMBezel = 18, IMChin = 30, IMMargin = 12, IMStrip = 24 };

@interface IMMachineWindow () <NSWindowDelegate>
@end

@interface IMMachineContent : IMWoodView
@property (copy) NSArray *screens;
@property (copy) NSArray *names;
@property (strong) IMDeskView *desk;
@property (copy) NSString *status;
@property NSUInteger focused;
@end

@implementation IMMachineContent
- (void) resizeSubviewsWithOldSize: (NSSize)old
{
  [self arrange];
}

- (CGFloat) deskWidth
{
  return [_desk isHidden] ? 0 : IMDeskWidth;
}

/* Lays the screens side by side in equal cells, the desk at their right. */
- (void) arrange
{
  NSSize size = [self bounds].size;
  NSUInteger count = [_screens count];
  CGFloat strip = [_desk isHidden] ? IMStrip : 0;
  CGFloat cell = floor((size.width - [self deskWidth]) / count);
  CGFloat width = cell - 2 * (IMMargin + IMBezel);
  CGFloat height = size.height - strip - 2 * IMMargin - IMBezel - IMChin;
  CGFloat scale = MAX(0.1, MIN(width / IM_ALTO_WIDTH, height / IM_ALTO_HEIGHT));
  NSSize screen = NSMakeSize(floor(IM_ALTO_WIDTH * scale),
                             floor(IM_ALTO_HEIGHT * scale));

  for (NSUInteger i = 0; i < count; i++)
    {
      NSView *view = [_screens objectAtIndex: i];

      [view setFrame: NSMakeRect(floor(i * cell + (cell - screen.width) / 2),
        floor(strip + IMMargin + IMChin + (height - screen.height) / 2),
        screen.width, screen.height)];
      [[self window] invalidateCursorRectsForView: view];
    }
  [_desk setFrame: NSMakeRect(size.width - IMDeskWidth, 0, IMDeskWidth,
                              size.height)];
  [self setNeedsDisplay: YES];
}

- (void) drawRect: (NSRect)dirty
{
  [super drawRect: dirty];
  for (NSUInteger i = 0; i < [_screens count]; i++)
    {
      NSRect screen = [[_screens objectAtIndex: i] frame];
      NSRect cabinet = NSMakeRect(screen.origin.x - IMBezel, screen.origin.y - IMChin,
                                  screen.size.width + 2 * IMBezel,
                                  screen.size.height + IMBezel + IMChin);
      BOOL focused = i == _focused;

      IMCabinet(cabinet, 16, NO);
      /* The mask of the tube. */
      [IMColor(0.12, 0.11, 0.1, 1) set];
      [IMRounded(NSInsetRect(screen, -6, -6), 8) fill];
      IMText([_names objectAtIndex: i],
             NSMakeRect(screen.origin.x + 16, cabinet.origin.y + 3,
                        screen.size.width - 32, 17), 12, focused,
             IMColor(0.22, 0.19, 0.14, 1), NSCenterTextAlignment);
      IMLamp(NSMakePoint(NSMaxX(screen) - 6, cabinet.origin.y + 13), 4,
             IMColor(0.3, 0.95, 0.35, 1), focused);
    }
  if ([_desk isHidden])
    {
      IMText(_status, NSMakeRect(IMMargin, 4, [self bounds].size.width - 2 * IMMargin, 17),
             11, NO, [NSColor whiteColor], NSCenterTextAlignment);
    }
}
@end

@implementation IMMachineWindow
{
  IMEmulation *emulation;
  IMDemo *demo;
  NSWindow *window;
  IMMachineContent *content;
  NSTimer *timer;
  NSMutableArray *screens;
  NSUInteger tick;
}

- (instancetype) initWithEmulation: (IMEmulation *)e demo: (IMDemo *)d
{
  if ((self = [super init]) == nil)
    {
      return nil;
    }
  emulation = e;
  demo = d;

  NSUInteger count = [emulation machineCount];
  NSRect visible = [[NSScreen mainScreen] visibleFrame];
  BOOL desk = [[NSUserDefaults standardUserDefaults] boolForKey: IMPrefDesk];
  CGFloat side = desk ? IMDeskWidth : 0;
  CGFloat around = 2 * (IMMargin + IMBezel);
  CGFloat above = 2 * IMMargin + IMBezel + IMChin + (desk ? 0 : IMStrip);
  CGFloat scale = MIN(1.0, MIN((visible.size.height - 80 - above) / IM_ALTO_HEIGHT,
    (visible.size.width - 40 - side - count * around) / (count * IM_ALTO_WIDTH)));
  NSSize size = NSMakeSize(count * (floor(IM_ALTO_WIDTH * scale) + around) + side,
    MAX(floor(IM_ALTO_HEIGHT * scale) + above, desk ? IMDeskHeight : 0));

  window = IMWindow(size, demo.name,
    NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
    | NSResizableWindowMask);
  [window setContentMinSize:
    NSMakeSize(count * 240 + side, desk ? IMDeskHeight : 360)];
  [window setDelegate: self];
  [window setAcceptsMouseMovedEvents: YES];

  content = [[IMMachineContent alloc]
    initWithFrame: NSMakeRect(0, 0, size.width, size.height)];
  [content setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  [content setAutoresizesSubviews: YES];
  screens = [NSMutableArray array];
  NSMutableArray *names = [NSMutableArray array];
  for (NSUInteger i = 0; i < count; i++)
    {
      IMScreenView *screen = [[IMScreenView alloc] initWithEmulation: emulation
                                                             machine: i];

      [content addSubview: screen];
      [screens addObject: screen];
      [names addObject: [emulation labelOfMachine: i] ?: @""];
    }
  content.screens = screens;
  content.names = names;
  content.desk = [[IMDeskView alloc] initWithEmulation: emulation owner: self];
  [content.desk setHidden: !desk];
  [content addSubview: content.desk];
  [window setContentView: content];
  [content arrange];

  NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
  [center addObserver: self selector: @selector(focusChanged:)
                 name: IMScreenFocused object: nil];
  [center addObserver: self selector: @selector(preferences:)
                 name: IMPreferencesChanged object: nil];
  [self preferences: nil];
  return self;
}

- (IMEmulation *) emulation
{
  return emulation;
}

- (IMDemo *) demo
{
  return demo;
}

- (NSWindow *) window
{
  return window;
}

- (void) preferences: (NSNotification *)note
{
  [emulation setMuted:
    ![[NSUserDefaults standardUserDefaults] boolForKey: IMPrefSound]];
  [content.desk setHidden:
    ![[NSUserDefaults standardUserDefaults] boolForKey: IMPrefDesk]];
  [content arrange];
}

- (void) focusChanged: (NSNotification *)note
{
  content.focused = [emulation focusedMachine];
  [content setNeedsDisplay: YES];
}

- (void) show
{
  [window makeKeyAndOrderFront: nil];
  [window makeFirstResponder: [screens objectAtIndex: 0]];
  [self focusChanged: nil];
  timer = [NSTimer scheduledTimerWithTimeInterval: 1.0 / 30 target: self
    selector: @selector(tick:) userInfo: nil repeats: YES];
  [[NSRunLoop currentRunLoop] addTimer: timer forMode: NSEventTrackingRunLoopMode];
}

- (void) tick: (NSTimer *)t
{
  for (IMScreenView *screen in screens)
    {
      [screen refresh];
    }
  [content.desk refresh];
  if (tick++ % 15 == 0)
    {
      [self showStatus];
    }
}

- (void) showStatus
{
  NSUInteger m = [emulation focusedMachine];
  NSString *halt = [emulation haltReasonOfMachine: m];
  NSString *text;

  if (halt != nil)
    {
      text = [@"Halted: " stringByAppendingString: halt];
    }
  else if ([emulation isOff: m])
    {
      text = @"Off. Press BOOT to start it.";
    }
  else if ([emulation paused])
    {
      text = @"Paused.";
    }
  else
    {
      NSString *speed = [emulation speedOfMachine: m];
      text = [NSString stringWithFormat: @"%@%@Left click RED, middle or Alt click YELLOW, right BLUE.",
        speed ?: @"", speed != nil ? @". " : @""];
    }
  if ([emulation printedPages] > 0)
    {
      text = [text stringByAppendingFormat: @" Printed pages: %lu.",
        (unsigned long)[emulation printedPages]];
    }
  if (![content.status isEqualToString: text])
    {
      content.status = text;
      content.desk.status = text;
      [content setNeedsDisplay: YES];
    }
}

- (void) windowDidResignKey: (NSNotification *)note
{
  [emulation releaseAll];
}

- (void) windowWillClose: (NSNotification *)note
{
  [timer invalidate];
  timer = nil;
  [[NSNotificationCenter defaultCenter] removeObserver: self];
  [emulation stop];
  if (_closed != nil)
    {
      _closed();
    }
}

- (void) close
{
  [window close];
}

- (void) paste: (id)sender
{
  NSString *text = [[NSPasteboard generalPasteboard]
    stringForType: NSStringPboardType];

  if (text != nil)
    {
      text = [text stringByReplacingOccurrencesOfString: @"\r\n" withString: @"\r"];
      text = [text stringByReplacingOccurrencesOfString: @"\n" withString: @"\r"];
      [emulation typeText: text];
    }
}

- (void) togglePause: (id)sender
{
  [emulation setPaused: ![emulation paused]];
  [self showStatus];
}

- (void) togglePower: (id)sender
{
  [emulation setPowerOfFocused: [emulation isOff: [emulation focusedMachine]]];
  [self showStatus];
}

- (void) typeCommand: (id)sender
{
  IMCommand *command = [sender representedObject];

  /* Smalltalk-72 runs a line that ends with a backquote. */
  NSString *text = command.text;
  if (![text hasSuffix: @"`"])
    {
      text = [text stringByAppendingString: @"\r"];
    }
  [emulation typeText: text];
}

- (void) pressAltoKey: (int)key
{
  [emulation altoKey: key down: YES];
  [emulation altoKey: key down: NO];
}

/* Left shift and the bottom blank key, which the Alto's system reads as an
   abort. */
- (void) pressAbort: (id)sender
{
  [emulation altoKey: IMAltoShift() down: YES];
  [emulation altoKey: IMAltoBlankBottom() down: YES];
  [emulation altoKey: IMAltoBlankBottom() down: NO];
  [emulation altoKey: IMAltoShift() down: NO];
}

- (void) clickButton: (int)button
{
  [emulation mouseButton: button down: YES];
  [emulation mouseButton: button down: NO];
}

- (void) save: (NSData *)data name: (NSString *)name type: (NSString *)type
{
  NSSavePanel *panel = [NSSavePanel savePanel];

  [panel setRequiredFileType: type];
  if ([panel runModalForDirectory: NSHomeDirectory()
                             file: name] == NSFileHandlingPanelOKButton)
    {
      NSError *error = nil;

      if (![data writeToFile: [[panel URL] path] options: NSDataWritingAtomic
                       error: &error])
        {
          NSRunAlertPanel(@"Could Not Save the File", @"%@", @"OK", nil, nil,
                          [error localizedDescription]);
        }
    }
}

- (void) saveScreenshot: (id)sender
{
  NSBitmapImageRep *image = [[screens objectAtIndex: [emulation focusedMachine]] screenImage];
  NSData *png = [image representationUsingType: NSPNGFileType properties: @{}];

  [self save: png name: [demo.name stringByAppendingPathExtension: @"png"]
        type: @"png"];
}

- (void) savePrintedPages: (id)sender
{
  if ([emulation printedPages] == 0)
    {
      NSRunAlertPanel(@"Nothing Was Printed", @"Print on the Alto first.",
                      @"OK", nil, nil);
      return;
    }
  [self save: [emulation printedPagesPDF]
        name: [demo.name stringByAppendingPathExtension: @"pdf"] type: @"pdf"];
}
@end
