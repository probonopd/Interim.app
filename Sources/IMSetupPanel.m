/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMSetupPanel.h"
#import "IMViews.h"

/* What upstream's README says the files take, to draw the progress bar. */
/* What a full download leaves on disk before it is trimmed. */
static const double IM_EXPECTED_BYTES = 2.3e9;

@implementation IMSetupPanel
{
  IMResources *resources;
  NSWindow *window;
  NSTextField *title;
  NSTextField *status;
  NSProgressIndicator *bar;
  NSButton *primary;
  NSButton *secondary;
  NSTimer *timer;
  IMScript *running;
  NSArray *packs;
  NSArray *allPacks;
  NSArray *alone;
  BOOL fetching;
  NSString *demo;
  NSMutableArray *steps;
  void (^ready)(void);
  BOOL measuring;
}

enum { Width = 480, Height = 150 };

- (instancetype) initWithResources: (IMResources *)r
                          allPacks: (NSArray *)all
{
  if ((self = [super init]) != nil)
    {
      resources = r;
      allPacks = [all copy];
    }
  return self;
}

- (void) build
{
  NSView *view;
  CGFloat inner = Width - 2 * IM_SIDE_MARGIN;
  CGFloat y = Height - IM_TOP_MARGIN - IM_LINE_HEIGHT;

  window = IMWindow(NSMakeSize(Width, Height), @"Getting Disks",
                    NSTitledWindowMask | NSClosableWindowMask);
  view = [window contentView];
  title = IMLabel(view, NSMakeRect(IM_SIDE_MARGIN, y, inner, IM_LINE_HEIGHT), @"");
  [title setFont: [NSFont boldSystemFontOfSize: [NSFont systemFontSize]]];
  y -= IM_SPACE_12 + IM_FIELD_HEIGHT;
  bar = [[NSProgressIndicator alloc] initWithFrame:
    NSMakeRect(IM_SIDE_MARGIN, y, inner, IM_FIELD_HEIGHT)];
  [bar setMinValue: 0];
  [bar setMaxValue: 1];
  [view addSubview: bar];
  y -= IM_SPACE_8 + 2 * IM_LINE_HEIGHT;
  status = IMLabel(view, NSMakeRect(IM_SIDE_MARGIN, y, inner, 2 * IM_LINE_HEIGHT), @"");
  [status setFont: [NSFont systemFontOfSize: [NSFont smallSystemFontSize]]];
  primary = IMButton(view,
    NSMakeRect(Width - IM_SIDE_MARGIN - IM_BUTTON_WIDTH, IM_BOTTOM_MARGIN,
               IM_BUTTON_WIDTH, IM_BUTTON_HEIGHT), @"Cancel", self, @selector(primary:));
  secondary = IMButton(view,
    NSMakeRect(Width - IM_SIDE_MARGIN - 2 * IM_BUTTON_WIDTH - IM_BUTTON_GAP,
               IM_BOTTOM_MARGIN, IM_BUTTON_WIDTH, IM_BUTTON_HEIGHT),
    @"Show Log", self, @selector(showLog:));
  [window setDelegate: (id)self];
}

/* The window manager puts a window that is shown from a click in another
   one underneath that one, so raise it again once the click is over. */
- (void) show
{
  NSWindow *shown = window;

  [shown makeKeyAndOrderFront: nil];
  dispatch_async(dispatch_get_main_queue(), ^{
    if ([shown isVisible])
      {
        [shown orderFrontRegardless];
      }
  });
}

- (BOOL) busy
{
  return running != nil;
}

- (void) windowWillClose: (NSNotification *)note
{
  [self cancel];
}

- (void) getPacks: (NSArray *)wanted named: (NSString *)name
            ready: (void (^)(void))then
{
  if (running != nil)
    {
      [self show];
      NSBeep();
      return;
    }
  packs = [wanted copy];
  demo = [name copy];
  ready = [then copy];
  if (window == nil)
    {
      [self build];
    }
  [self startOver];
}

/* Works out what is still missing and asks before what takes long. */
- (void) startOver
{
  NSArray *missing = [resources missingForPacks: packs];
  NSArray *builds = [IMResources buildScriptsForPacks: missing];
  NSMutableArray *fetched = [missing mutableCopy];
  NSMutableArray *built = [NSMutableArray array];
  BOOL needsFetch;

  if ([missing count] == 0)
    {
      [self finish];
      return;
    }
  for (NSString *pack in missing)
    {
      if ([[IMResources buildScriptsForPacks: @[pack]] count] > 0)
        {
          [built addObject: pack];
        }
    }
  [fetched removeObjectsInArray: built];
  /* The build scripts need the PROMs and other packs. */
  needsFetch = [fetched count] > 0;
  /* A few files that sites have as they are need no full download. */
  alone = nil;
  if ([builds count] == 0 && [resources canFetchAlone: missing])
    {
      alone = [missing copy];
      needsFetch = NO;
    }
  /* A build reads more disks than the one it makes, which a fetch of
     single files may not have brought. */
  if ([builds count] > 0
      && [[resources missingForPacks: [resources recipeInputs]] count] > 0)
    {
      needsFetch = YES;
    }
  NSArray *tools = [IMResources missingCommandsForBuilding: [builds count] > 0];
  if ([tools count] > 0)
    {
      [self fail: [NSString stringWithFormat:
        @"These programs are needed to get the disks and are not installed: %@.",
        [tools componentsJoinedByString: @", "]]];
      return;
    }
  if ([builds count] > 0)
    {
      NSInteger answer = NSRunAlertPanel(@"Build Disks on This Computer?",
        @"%@ needs a disk that no site has. An emulated Alto makes it here, which takes from a few minutes to half an hour.",
        @"Build", @"Cancel", nil, demo);
      if (answer != NSAlertDefaultReturn)
        {
          return;
        }
    }
  steps = [NSMutableArray array];
  if (alone != nil)
    {
      [steps addObject: @"fetch-some.sh"];
    }
  if (needsFetch)
    {
      [steps addObject: @"fetch-resources.sh"];
    }
  [steps addObjectsFromArray: builds];
  [title setStringValue: [NSString stringWithFormat: @"Getting the disks for %@", demo]];
  [primary setTitle: @"Cancel"];
  [primary setKeyEquivalent: @"\e"];
  [self show];
  [self next];
}

- (void) next
{
  if ([steps count] == 0)
    {
      NSArray *still = [resources missingForPacks: packs];

      if ([still count] > 0)
        {
          [self fail: [NSString stringWithFormat:
            @"Still missing after the download: %@. A site may not be answering.",
            [still componentsJoinedByString: @", "]]];
          return;
        }
      [self finish];
      return;
    }
  NSString *script = [steps objectAtIndex: 0];
  BOOL fetch = [script isEqualToString: @"fetch-resources.sh"];
  BOOL some = [script isEqualToString: @"fetch-some.sh"];

  [steps removeObjectAtIndex: 0];
  fetching = fetch;
  [status setStringValue: fetch
    ? @"Once: 220 MB to download, 2 GB free space to unpack..."
    : some ? @"Downloading and verifying..."
    : @"Building a disk on an emulated Alto..."];
  [bar setIndeterminate: !fetch];
  [bar setDoubleValue: 0];
  [bar startAnimation: self];
  if (fetch)
    {
      timer = [NSTimer scheduledTimerWithTimeInterval: 3 target: self
        selector: @selector(measure:) userInfo: nil repeats: YES];
    }
  NSArray *arguments = some
    ? [@[ [resources resources],
          [[resources folder] stringByAppendingPathComponent: @"Sources.txt"] ]
        arrayByAddingObjectsFromArray: alone]
    : @[];
  running = [[IMScript alloc] initWithResources: resources name: script
                                      arguments: arguments];
  __weak IMSetupPanel *weak = self;
  BOOL started = [running
    start: ^(NSString *line) { [weak line: line]; }
     done: ^(NSString *error) { [weak done: error]; }];
  if (!started)
    {
      running = nil;
      [self fail: [NSString stringWithFormat: @"Cannot start %@.", script]];
    }
}

- (void) line: (NSString *)line
{
  NSString *text = [line hasPrefix: @"fetch-resources: "]
    ? [line substringFromIndex: 17] : line;

  [status setStringValue: text];
}

- (void) measure: (NSTimer *)t
{
  if (measuring)
    {
      return;
    }
  measuring = YES;
  IMResources *r = resources;
  __weak IMSetupPanel *weak = self;
  [NSThread detachNewThreadWithBlock: ^{
    @autoreleasepool
      {
        double fraction = [r downloadedBytes] / IM_EXPECTED_BYTES;

        dispatch_async(dispatch_get_main_queue(), ^{ [weak progress: fraction]; });
      }
  }];
}

- (void) progress: (double)fraction
{
  measuring = NO;
  if (running != nil && ![bar isIndeterminate])
    {
      [bar setDoubleValue: MIN(fraction, 0.98)];
    }
}

- (void) done: (NSString *)error
{
  /* A failed download keeps what it has, so that trying again is short. */
  if (fetching && (error == nil || [[resources missingForPacks: packs] count] == 0))
    {
      [resources trimKeeping: allPacks];
    }
  running = nil;
  [timer invalidate];
  timer = nil;
  [bar stopAnimation: self];
  if ([error isEqualToString: @"Cancelled."])
    {
      ready = nil;
      return;
    }
  if (error != nil)
    {
      /* A script that could not get every file has installed the rest. */
      if ([[resources missingForPacks: packs] count] == 0)
        {
          [self finish];
          return;
        }
      [self fail: error];
      return;
    }
  [self next];
}

- (void) fail: (NSString *)error
{
  [timer invalidate];
  timer = nil;
  [bar setIndeterminate: NO];
  [bar setDoubleValue: 0];
  [title setStringValue: @"The disks could not be got"];
  [status setStringValue: error];
  [primary setTitle: @"Try Again"];
  [primary setKeyEquivalent: @"\r"];
  [self show];
}

- (void) finish
{
  void (^then)(void) = ready;

  ready = nil;
  [window setDelegate: nil];
  [window orderOut: nil];
  [window setDelegate: (id)self];
  if (then != nil)
    {
      then();
    }
}

- (void) primary: (id)sender
{
  if (running != nil)
    {
      [self cancel];
      [window orderOut: nil];
    }
  else
    {
      [self startOver];
    }
}

- (void) cancel
{
  [running cancel];
  [timer invalidate];
  timer = nil;
}

- (void) showLog: (id)sender
{
  if (![[NSWorkspace sharedWorkspace] openFile: [resources logFile]])
    {
      NSBeep();
    }
}
@end
