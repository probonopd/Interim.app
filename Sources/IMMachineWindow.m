/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMMachineWindow.h"
#import "IMKeyMap.h"
#import "IMPreferences.h"
#import "IMScreenView.h"
#import "IMViews.h"

/* One Alto with its label above. */
enum { IMLabelHeight = 17 };

@interface IMMachineWindow () <NSWindowDelegate>
@end

@interface IMMachineContent : NSView
@property (copy) NSArray *screens;
@property (copy) NSArray *labels;
@property (strong) NSTextField *status;
@end

@implementation IMMachineContent
/* Lays the screens side by side in equal cells above the status line. */
- (void) resizeSubviewsWithOldSize: (NSSize)old
{
  [self arrange];
}

- (void) arrange
{
  NSSize size = [self bounds].size;
  NSUInteger count = [_screens count];
  CGFloat bottom = IM_SPACE_8 + IM_LINE_HEIGHT + IM_SPACE_8;
  CGFloat labels = count > 1 ? IMLabelHeight + IM_SPACE_8 : 0;
  CGFloat gap = IM_SPACE_12;
  CGFloat width = floor((size.width - (count - 1) * gap) / count);

  [_status setFrame: NSMakeRect(IM_SPACE_12, IM_SPACE_8,
                                size.width - 2 * IM_SPACE_12, IM_LINE_HEIGHT)];
  for (NSUInteger i = 0; i < count; i++)
    {
      CGFloat x = i * (width + gap);

      [[_screens objectAtIndex: i] setFrame:
        NSMakeRect(x, bottom, width, size.height - bottom - labels)];
      [[_labels objectAtIndex: i] setFrame:
        NSMakeRect(x, size.height - IMLabelHeight - IM_SPACE_8 / 2, width, IMLabelHeight)];
      [[_labels objectAtIndex: i] setHidden: count < 2];
      [[self window] invalidateCursorRectsForView: [_screens objectAtIndex: i]];
    }
  [self setNeedsDisplay: YES];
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
  CGFloat bottom = IM_SPACE_8 * 2 + IM_LINE_HEIGHT;
  CGFloat labels = count > 1 ? IMLabelHeight + IM_SPACE_8 : 0;
  CGFloat scale = MIN(1.0, MIN((visible.size.height - 80 - bottom - labels) / IM_ALTO_HEIGHT,
    (visible.size.width - 40 - (count - 1) * IM_SPACE_12) / (count * IM_ALTO_WIDTH)));
  NSSize size = NSMakeSize(count * floor(IM_ALTO_WIDTH * scale) + (count - 1) * IM_SPACE_12,
                           floor(IM_ALTO_HEIGHT * scale) + bottom + labels);

  window = IMWindow(size, demo.name,
    NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
    | NSResizableWindowMask);
  [window setContentMinSize: NSMakeSize(count * 200, 300)];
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
      NSTextField *label = IMLabel(content, NSZeroRect,
                                   [emulation labelOfMachine: i]);

      [label setAlignment: NSCenterTextAlignment];
      [content addSubview: screen];
      [screens addObject: screen];
      [names addObject: label];
    }
  content.screens = screens;
  content.labels = names;
  content.status = IMLabel(content, NSZeroRect, @"");
  [content.status setFont: [NSFont systemFontOfSize: [NSFont smallSystemFontSize]]];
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
  [content arrange];
}

- (void) focusChanged: (NSNotification *)note
{
  NSUInteger count = [screens count];

  for (NSUInteger i = 0; i < count; i++)
    {
      [[content.labels objectAtIndex: i] setFont:
        i == [emulation focusedMachine]
          ? [NSFont boldSystemFontOfSize: [NSFont systemFontSize]]
          : [NSFont systemFontOfSize: [NSFont systemFontSize]]];
    }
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
      text = @"Off. Choose Alto > Power On to start it.";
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
  [content.status setStringValue: text];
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
