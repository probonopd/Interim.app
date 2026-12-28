/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMAppController.h"
#import "IMCatalogue.h"
#import "IMEmulation.h"
#import "IMHelpText.h"
#import "IMLauncher.h"
#import "IMMachineWindow.h"
#import "IMMenus.h"
#import "IMPreferences.h"
#import "IMResources.h"
#import "IMSetupPanel.h"
#import "IMViews.h"

@implementation IMAppController
{
  IMCatalogue *catalogue;
  IMResources *resources;
  IMLauncher *launcher;
  IMSetupPanel *setup;
  IMPreferences *preferences;
  IMMachineWindow *machine;
  NSWindow *helpWindow;
  NSTextView *helpText;
}

- (NSString *) supportFolder
{
  NSString *library = [NSSearchPathForDirectoriesInDomains(
    NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];

  return [library stringByAppendingPathComponent: @"Interim"];
}

- (void) applicationWillFinishLaunching: (NSNotification *)note
{
  IMRegisterDefaults();
  [NSApp setMainMenu: IMMainMenu()];
}

- (void) applicationDidFinishLaunching: (NSNotification *)note
{
  NSString *bundled = [[[NSBundle mainBundle] resourcePath]
    stringByAppendingPathComponent: @"Upstream"];
  NSError *error = nil;

  resources = [[IMResources alloc] initWithBundled: bundled
                                           support: [self supportFolder]];
  if (![resources prepare: &error])
    {
      NSRunAlertPanel(@"Interim Cannot Start",
        @"The emulator's files could not be put into your Library: %@",
        @"Quit", nil, nil, [error localizedDescription]);
      [NSApp terminate: nil];
      return;
    }
  catalogue = [[IMCatalogue alloc] initWithResources: [resources resources]];
  for (NSString *problem in [catalogue problems])
    {
      NSLog(@"Interim: %@", problem);
    }
  NSMutableSet *allPacks = [NSMutableSet set];
  for (IMDemo *demo in catalogue.demos)
    {
      [allPacks addObjectsFromArray: demo.packs];
    }
  setup = [[IMSetupPanel alloc] initWithResources: resources
                                         allPacks: [allPacks allObjects]];
  preferences = [[IMPreferences alloc] initWithResources: resources];
  launcher = [[IMLauncher alloc] initWithCatalogue: catalogue];
  __weak IMAppController *weak = self;
  launcher.start = ^(IMDemo *demo) { [weak startDemo: demo]; };
  [launcher show: nil];

  /* "-demo runs/pinball.json" starts a demo right away. */
  NSString *wanted = [[NSUserDefaults standardUserDefaults] stringForKey: @"demo"];
  IMDemo *demo = wanted != nil ? [catalogue demoWithIdentifier: wanted] : nil;
  if (demo != nil)
    {
      [launcher select: demo];
      [self startDemo: demo];
    }
}

- (BOOL) applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)app
{
  return NO;
}

- (NSApplicationTerminateReply) applicationShouldTerminate: (NSApplication *)app
{
  [setup cancel];
  [[machine emulation] stop];
  return NSTerminateNow;
}

- (void) startDemo: (IMDemo *)demo
{
  __weak IMAppController *weak = self;

  [setup getPacks: demo.packs named: demo.name ready: ^{
    [weak run: demo];
  }];
}

- (void) run: (IMDemo *)demo
{
  NSString *error = nil;
  IMEmulation *emulation;

  [preferences refresh];
  [machine close];
  machine = nil;
  emulation = [[IMEmulation alloc]
    initWithResources: [resources resources] restricted: [resources restricted]
           identifier: demo.identifier
            interface: [[NSUserDefaults standardUserDefaults]
                         stringForKey: IMPrefInterface]
              station: [[NSUserDefaults standardUserDefaults]
                         stringForKey: IMPrefStation]
                error: &error];
  if (emulation == nil)
    {
      NSRunAlertPanel(@"The Demo Cannot Start", @"%@", @"OK", nil, nil, error);
      return;
    }
  machine = [[IMMachineWindow alloc] initWithEmulation: emulation demo: demo];
  __weak IMAppController *weak = self;
  __weak IMMachineWindow *window = machine;
  machine.closed = ^{ [weak closed: window]; };
  [self fillCommands];
  [machine show];
}

- (void) closed: (IMMachineWindow *)window
{
  if (window == machine)
    {
      machine = nil;
      [self fillCommands];
      [launcher show: nil];
    }
}

/* The commands upstream offers for the Altos of the running demo. */
- (void) fillCommands
{
  NSMenu *menu = nil;

  for (NSMenuItem *top in (NSArray *)[[NSApp mainMenu] itemArray])
    {
      NSMenuItem *item = (NSMenuItem *)[[top submenu] itemWithTag: 1000];

      if (item != nil)
        {
          menu = [item submenu];
        }
    }
  while ([menu numberOfItems] > 0)
    {
      [menu removeItemAtIndex: 0];
    }
  IMEmulation *emulation = [machine emulation];
  for (NSUInteger m = 0; m < [emulation machineCount]; m++)
    {
      NSArray *commands = [emulation commandsOfMachine: m];

      if ([emulation machineCount] > 1 && [commands count] > 0)
        {
          if ([menu numberOfItems] > 0)
            {
              [menu addItem: [NSMenuItem separatorItem]];
            }
          [[menu addItemWithTitle: [emulation labelOfMachine: m] action: NULL
                    keyEquivalent: @""] setEnabled: NO];
        }
      for (IMCommand *command in commands)
        {
          NSMenuItem *item = (NSMenuItem *)[menu addItemWithTitle: command.label
            action: @selector(typeCommand:) keyEquivalent: @""];

          [item setRepresentedObject: command];
          [item setTag: m];
        }
    }
}

/* Actions of the menus. */

- (BOOL) validateMenuItem: (NSMenuItem *)item
{
  SEL action = [item action];

  if (action == @selector(showPreferences:) || action == @selector(showLauncher:)
      || action == @selector(showUsingAlto:))
    {
      return YES;
    }
  if (action == @selector(showDemoHelp:))
    {
      return machine != nil || [launcher selectedDemo] != nil;
    }
  if (machine == nil)
    {
      return NO;
    }
  if (action == @selector(toggleClose:))
    {
      [item setState: [machine isClose] ? NSOnState : NSOffState];
      return machine != nil
        && [[NSUserDefaults standardUserDefaults] boolForKey: IMPrefDesk];
    }
  if (action == @selector(chooseSpeed:))
    {
      [item setState: [[machine emulation] speed] == [item tag] ? NSOnState : NSOffState];
    }
  if (action == @selector(togglePause:))
    {
      [item setTitle: [[machine emulation] paused] ? @"Resume" : @"Pause"];
    }
  if (action == @selector(togglePower:))
    {
      IMEmulation *e = [machine emulation];
      [item setTitle: [e isOff: [e focusedMachine]] ? @"Power On" : @"Power Off"];
    }
  return YES;
}

- (void) showPreferences: (id)sender
{
  [preferences show: sender];
}

- (void) showLauncher: (id)sender
{
  [launcher show: sender];
}

- (void) restartDemo: (id)sender
{
  IMDemo *demo = [machine demo];

  if (demo != nil)
    {
      [self run: demo];
    }
}

- (void) paste: (id)sender
{
  [machine paste: sender];
}

- (void) toggleClose: (id)sender
{
  [machine toggleClose: sender];
}

- (void) chooseSpeed: (id)sender
{
  [machine setSpeed: [sender tag]];
}

- (void) togglePause: (id)sender
{
  [machine togglePause: sender];
}

- (void) togglePower: (id)sender
{
  [machine togglePower: sender];
}

- (void) typeCommand: (id)sender
{
  [[machine emulation] focusMachine: [sender tag]];
  [machine typeCommand: sender];
}

- (void) pressKey: (id)sender
{
  [machine pressAltoKey: (int)[sender tag]];
}

- (void) pressAbort: (id)sender
{
  [machine pressAbort: sender];
}

- (void) clickButton: (id)sender
{
  [machine clickButton: (int)[sender tag]];
}

- (void) saveScreenshot: (id)sender
{
  [machine saveScreenshot: sender];
}

- (void) savePrintedPages: (id)sender
{
  [machine savePrintedPages: sender];
}

- (void) showHelp: (NSString *)html title: (NSString *)title
{
  if (helpWindow == nil)
    {
      helpWindow = IMWindow(NSMakeSize(520, 560), @"Help",
        NSTitledWindowMask | NSClosableWindowMask | NSResizableWindowMask);
      NSScrollView *scroll = [[NSScrollView alloc]
        initWithFrame: [[helpWindow contentView] bounds]];
      [scroll setHasVerticalScroller: YES];
      [scroll setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
      helpText = [[NSTextView alloc] initWithFrame: [[scroll contentView] bounds]];
      [helpText setEditable: NO];
      [helpText setDelegate: IMLinkOpener()];
      [helpText setVerticallyResizable: YES];
      [helpText setAutoresizingMask: NSViewWidthSizable];
      [helpText setMaxSize: NSMakeSize(1e7, 1e7)];
      [[helpText textContainer] setWidthTracksTextView: YES];
      [helpText setTextContainerInset: NSMakeSize(IM_SPACE_16, IM_SPACE_16)];
      [scroll setDocumentView: helpText];
      [[helpWindow contentView] addSubview: scroll];
    }
  [helpWindow setTitle: title];
  [[helpText textStorage] setAttributedString: IMHelpText(html ?: @"<p>There is no help.</p>")];
  [helpText scrollRangeToVisible: NSMakeRange(0, 0)];
  [helpWindow makeKeyAndOrderFront: nil];
}

- (void) showUsingAlto: (id)sender
{
  [self showHelp: [catalogue usingInterimHTML] title: @"Using the Alto"];
}

- (void) showDemoHelp: (id)sender
{
  IMDemo *demo = [machine demo] ?: [launcher selectedDemo];

  [self showHelp: [catalogue helpHTMLForDemo: demo] title: demo.name];
}
@end
