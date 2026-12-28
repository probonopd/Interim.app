/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMMachineWindow.h"
#import "IMSceneView.h"
#import "IMKeyMap.h"
#import "IMPreferences.h"
#import "IMScreenView.h"
#import "IMViews.h"

@interface IMMachineWindow () <NSWindowDelegate>
@end

@implementation IMMachineWindow
{
  IMEmulation *emulation;
  IMDemo *demo;
  NSWindow *window;
  IMSceneView *content;
  NSTimer *timer;
  NSMutableArray *screens;
  NSUInteger tick;
  NSString *shownTitle;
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
  screens = [NSMutableArray array];
  NSMutableArray *names = [NSMutableArray array];
  for (NSUInteger i = 0; i < count; i++)
    {
      [screens addObject: [[IMScreenView alloc] initWithEmulation: emulation
                                                          machine: i]];
      [names addObject: [emulation labelOfMachine: i] ?: @""];
    }
  content = [[IMSceneView alloc] initWithEmulation: emulation owner: self
                                           screens: screens names: names];
  content.withoutDesk = ![[NSUserDefaults standardUserDefaults] boolForKey: IMPrefDesk];

  /* As large as the screen of this computer allows. */
  NSSize natural = [content naturalSize];
  NSRect visible = [[NSScreen mainScreen] visibleFrame];
  CGFloat scale = MIN(1.0, MIN((visible.size.height - 60) / natural.height,
                               (visible.size.width - 40) / natural.width));
  NSSize size = NSMakeSize(floor(natural.width * scale), floor(natural.height * scale));

  window = IMWindow(size, demo.name,
    NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
    | NSResizableWindowMask);
  [window setContentMinSize: NSMakeSize(480, 420)];
  [window setDelegate: self];
  [window setAcceptsMouseMovedEvents: YES];
  [content setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  [content setAutoresizesSubviews: YES];
  [window setContentView: content];
  [content setFrameSize: size];
  [content resizeSubviewsWithOldSize: size];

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
  content.withoutDesk = ![[NSUserDefaults standardUserDefaults] boolForKey: IMPrefDesk];
}

- (void) focusChanged: (NSNotification *)note
{
  [content setNeedsDisplay: YES];
}

- (void) toggleClose: (id)sender
{
  [content toggleClose];
}

- (BOOL) isClose
{
  return [content isClose];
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
  [emulation restIfQuiet:
    [[NSUserDefaults standardUserDefaults] boolForKey: IMPrefRest]];
  /* A resting Alto makes few frames, so fewer looks are enough. */
  const BOOL resting = [emulation resting];
  const NSUInteger now = tick++;

  if (resting && now % 10 != 0)
    {
      return;
    }
  for (IMScreenView *screen in screens)
    {
      [screen refresh];
    }
  [content refresh];
  if (now % (resting ? 10 : 15) == 0)
    {
      [self showStatus];
    }
}

/* What is unusual about the focused Alto goes into the title. */
- (void) showStatus
{
  NSUInteger m = [emulation focusedMachine];
  NSMutableArray *notes = [NSMutableArray array];

  if ([emulation haltReasonOfMachine: m] != nil)
    {
      [notes addObject: [@"halted: " stringByAppendingString:
                           [emulation haltReasonOfMachine: m]]];
    }
  else if ([emulation isOff: m])
    {
      [notes addObject: @"off"];
    }
  else if ([emulation paused])
    {
      [notes addObject: @"paused"];
    }
  else if ([emulation speed] != 1)
    {
      double measured = [emulation measuredSpeedOfMachine: m];

      [notes addObject: measured > 0
        ? [NSString stringWithFormat: @"%.1fx speed", measured] : @"faster"];
    }
  if ([emulation printedPages] > 0)
    {
      [notes addObject: [NSString stringWithFormat: @"printed pages: %lu",
        (unsigned long)[emulation printedPages]]];
    }
  NSString *title = [notes count] == 0 ? demo.name
    : [NSString stringWithFormat: @"%@ (%@)", demo.name,
        [notes componentsJoinedByString: @", "]];

  if (![title isEqualToString: shownTitle])
    {
      shownTitle = title;
      [window setTitle: title];
    }
}

- (void) setSpeed: (double)factor
{
  [emulation setSpeed: factor];
  [self showStatus];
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
