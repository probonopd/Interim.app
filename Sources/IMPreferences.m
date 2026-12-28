/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMPreferences.h"
#import "IMViews.h"

#include <ifaddrs.h>
#include <net/if.h>
#include <netinet/in.h>

NSString *const IMPrefWholeScale = @"IMWholeScale";
NSString *const IMPrefCRT = @"IMCRTLook";
NSString *const IMPrefColorMouse = @"IMColoredMouseButtons";
NSString *const IMPrefHidePointer = @"IMHidePointer";
NSString *const IMPrefSound = @"IMSound";
NSString *const IMPrefRest = @"IMRestWhenIdle";
NSString *const IMPrefDeskSounds = @"IMDeskSounds";
NSString *const IMPrefDesk = @"IMDesk";
NSString *const IMPrefControlKey = @"IMControlKey";
NSString *const IMPrefAltClick = @"IMAltClickYellow";
NSString *const IMPrefInterface = @"IMNetworkInterface";
NSString *const IMPrefStation = @"IMStationNumber";
NSString *const IMPreferencesChanged = @"IMPreferencesChanged";

void IMRegisterDefaults(void)
{
  [[NSUserDefaults standardUserDefaults] registerDefaults:
    @{ IMPrefWholeScale: @NO, IMPrefHidePointer: @YES, IMPrefSound: @YES,
       IMPrefDeskSounds: @YES, IMPrefDesk: @YES, IMPrefCRT: @YES,
       IMPrefColorMouse: @YES,
       IMPrefRest: @YES,
       IMPrefControlKey: @"control", IMPrefAltClick: @YES,
       IMPrefInterface: @"", IMPrefStation: @"" }];
}

static NSArray *IMInterfaces(void)
{
  NSMutableArray *names = [NSMutableArray array];
  struct ifaddrs *list = NULL, *i;

  if (getifaddrs(&list) != 0)
    {
      return names;
    }
  for (i = list; i != NULL; i = i->ifa_next)
    {
      if (i->ifa_addr != NULL && i->ifa_addr->sa_family == AF_INET
          && (i->ifa_flags & IFF_UP) && (i->ifa_flags & IFF_BROADCAST)
          && !(i->ifa_flags & IFF_LOOPBACK))
        {
          NSString *name = [NSString stringWithUTF8String: i->ifa_name];

          if (![names containsObject: name])
            {
              [names addObject: name];
            }
        }
    }
  freeifaddrs(list);
  return names;
}

@implementation IMPreferences
{
  IMResources *resources;
  NSWindow *window;
  NSTextField *size;
  NSArray *interfaces;
  NSPopUpButton *network;
  NSPopUpButton *control;
}

enum { Width = 420, LabelWidth = 130 };

- (instancetype) initWithResources: (IMResources *)r
{
  if ((self = [super init]) != nil)
    {
      resources = r;
    }
  return self;
}

- (NSButton *) checkbox: (NSString *)title key: (NSString *)key y: (CGFloat)y
{
  CGFloat x = IM_SIDE_MARGIN + LabelWidth + IM_SPACE_8;
  NSButton *box = [[NSButton alloc] initWithFrame:
    NSMakeRect(x, y, Width - x - IM_SIDE_MARGIN, IM_CHECKBOX_HEIGHT)];

  [box setButtonType: NSSwitchButton];
  [box setTitle: title];
  [box setState: [[NSUserDefaults standardUserDefaults] boolForKey: key]
                   ? NSOnState : NSOffState];
  [box setTarget: self];
  [box setAction: @selector(check:)];
  [box setIdentifier: key];
  [[window contentView] addSubview: box];
  return box;
}

- (void) check: (NSButton *)sender
{
  [[NSUserDefaults standardUserDefaults] setBool: [sender state] == NSOnState
                                          forKey: [sender identifier]];
  [self changed];
}

- (void) changed
{
  [[NSNotificationCenter defaultCenter]
    postNotificationName: IMPreferencesChanged object: nil];
}

- (void) heading: (NSString *)text y: (CGFloat)y
{
  NSTextField *label = IMLabel([window contentView],
    NSMakeRect(IM_SIDE_MARGIN, y, LabelWidth, IM_LINE_HEIGHT), text);

  [label setAlignment: NSRightTextAlignment];
}

- (NSPopUpButton *) popUp: (CGFloat)y action: (SEL)action
{
  CGFloat x = IM_SIDE_MARGIN + LabelWidth + IM_SPACE_8;
  NSPopUpButton *popUp = [[NSPopUpButton alloc]
    initWithFrame: NSMakeRect(x, y, Width - x - IM_SIDE_MARGIN, IM_FIELD_HEIGHT)
        pullsDown: NO];

  [popUp setTarget: self];
  [popUp setAction: action];
  [[window contentView] addSubview: popUp];
  return popUp;
}

- (void) build
{
  NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
  CGFloat y;
  /* The rows below, so that the last one keeps the bottom margin. */
  CGFloat height = IM_TOP_MARGIN + IM_CHECKBOX_HEIGHT
    + 6 * (IM_SPACE_8 + IM_CHECKBOX_HEIGHT)
    + 2 * (IM_SPACE_16 + IM_CHECKBOX_HEIGHT) + 2 * (IM_SPACE_16 + IM_FIELD_HEIGHT)
    + (IM_SPACE_8 + IM_FIELD_HEIGHT) + (IM_SPACE_20 + IM_LINE_HEIGHT) + (IM_SPACE_12 + IM_BUTTON_HEIGHT)
    + IM_BOTTOM_MARGIN;

  window = IMWindow(NSMakeSize(Width, height), @"Preferences",
                    NSTitledWindowMask | NSClosableWindowMask);
  y = height - IM_TOP_MARGIN - IM_CHECKBOX_HEIGHT;
  [self heading: @"Screen:" y: y];
  [self checkbox: @"Scale to Whole Multiples" key: IMPrefWholeScale y: y];
  y -= IM_SPACE_8 + IM_CHECKBOX_HEIGHT;
  [self checkbox: @"Hide Pointer over the Alto" key: IMPrefHidePointer y: y];
  y -= IM_SPACE_8 + IM_CHECKBOX_HEIGHT;
  [self checkbox: @"Show the Desk Beside the Alto" key: IMPrefDesk y: y];
  y -= IM_SPACE_8 + IM_CHECKBOX_HEIGHT;
  [self checkbox: @"Look Like the Alto's Tube" key: IMPrefCRT y: y];
  y -= IM_SPACE_8 + IM_CHECKBOX_HEIGHT;
  [self checkbox: @"Colored Mouse Buttons" key: IMPrefColorMouse y: y];
  y -= IM_SPACE_16 + IM_CHECKBOX_HEIGHT;
  [self heading: @"Sound:" y: y];
  [self checkbox: @"Play Sound" key: IMPrefSound y: y];
  y -= IM_SPACE_8 + IM_CHECKBOX_HEIGHT;
  [self checkbox: @"Play Desk Noises" key: IMPrefDeskSounds y: y];
  y -= IM_SPACE_16 + IM_CHECKBOX_HEIGHT;
  [self heading: @"When Idle:" y: y];
  [self checkbox: @"Slow the Alto Down" key: IMPrefRest y: y];
  y -= IM_SPACE_16 + IM_FIELD_HEIGHT;
  [self heading: @"Alto CTRL Key:" y: y];
  control = [self popUp: y action: @selector(control:)];
  [control addItemWithTitle: @"Control"];
  [control addItemWithTitle: @"Alt"];
  [control selectItemAtIndex:
    [[defaults stringForKey: IMPrefControlKey] isEqualToString: @"alternate"] ? 1 : 0];
  y -= IM_SPACE_8 + IM_CHECKBOX_HEIGHT;
  [self checkbox: @"Alt and Click Is the YELLOW Button" key: IMPrefAltClick y: y];
  y -= IM_SPACE_16 + IM_FIELD_HEIGHT;
  [self heading: @"Network:" y: y];
  network = [self popUp: y action: @selector(network:)];
  interfaces = IMInterfaces();
  [network addItemWithTitle: @"Automatic"];
  for (NSString *name in interfaces)
    {
      [network addItemWithTitle: name];
    }
  NSUInteger at = [interfaces indexOfObject: [defaults stringForKey: IMPrefInterface]];
  [network selectItemAtIndex: at == NSNotFound ? 0 : at + 1];

  y -= IM_SPACE_8 + IM_FIELD_HEIGHT;
  [self heading: @"Station Number:" y: y];
  NSTextField *station = [[NSTextField alloc] initWithFrame:
    NSMakeRect(IM_SIDE_MARGIN + LabelWidth + IM_SPACE_8, y, IM_BUTTON_WIDTH,
               IM_FIELD_HEIGHT)];
  [station setStringValue: [defaults stringForKey: IMPrefStation]];
  [[station cell] setPlaceholderString: @"Random"];
  [station setToolTip: @"This Alto on the network cable, octal 1 to 375."];
  [station setDelegate: (id)self];
  [[window contentView] addSubview: station];

  y -= IM_SPACE_20 + IM_LINE_HEIGHT;
  [self heading: @"Disks:" y: y];
  size = IMLabel([window contentView],
    NSMakeRect(IM_SIDE_MARGIN + LabelWidth + IM_SPACE_8, y,
               Width - 2 * IM_SIDE_MARGIN - LabelWidth - IM_SPACE_8, IM_LINE_HEIGHT), @"");
  y -= IM_SPACE_12 + IM_BUTTON_HEIGHT;
  CGFloat x = IM_SIDE_MARGIN + LabelWidth + IM_SPACE_8;
  IMButton([window contentView], NSMakeRect(x, y, 100, IM_BUTTON_HEIGHT),
           @"Show Folder", self, @selector(reveal:));
  IMButton([window contentView],
           NSMakeRect(x + 100 + IM_BUTTON_GAP, y, 130, IM_BUTTON_HEIGHT),
           @"Remove Disks...", self, @selector(remove:));
}

- (void) refresh
{
  if (size != nil)
    {
      unsigned long long bytes = [resources downloadedBytes];

      [size setStringValue: bytes == 0 ? @"Not downloaded yet."
        : bytes < 1000000000
        ? [NSString stringWithFormat: @"%.0f MB downloaded", bytes / 1e6]
        : [NSString stringWithFormat: @"%.1f GB downloaded", bytes / 1e9]];
    }
}

- (void) show: (id)sender
{
  if (window == nil)
    {
      [self build];
    }
  [self refresh];
  [window makeKeyAndOrderFront: nil];
}

- (void) control: (id)sender
{
  [[NSUserDefaults standardUserDefaults]
    setObject: [control indexOfSelectedItem] == 1 ? @"alternate" : @"control"
       forKey: IMPrefControlKey];
  [self changed];
}

- (void) network: (id)sender
{
  NSInteger at = [network indexOfSelectedItem];

  [[NSUserDefaults standardUserDefaults]
    setObject: at <= 0 ? @"" : [interfaces objectAtIndex: at - 1]
       forKey: IMPrefInterface];
  [self changed];
}

- (void) controlTextDidChange: (NSNotification *)notification
{
  NSString *text = [[notification object] stringValue];
  char *end = NULL;
  long number = strtol([text UTF8String], &end, 8);

  /* Anything else means a random number. */
  BOOL valid = [text length] > 0 && *end == '\0' && number >= 1 && number <= 0375;

  [[NSUserDefaults standardUserDefaults] setObject: valid ? text : @""
                                            forKey: IMPrefStation];
}

- (void) reveal: (id)sender
{
  [[NSWorkspace sharedWorkspace] openFile: [resources folder]];
}

- (void) remove: (id)sender
{
  NSInteger answer = NSRunAlertPanel(@"Remove the Downloaded Disks?",
    @"All PROMs and disks that were downloaded and built are deleted. They are downloaded again when a demo needs them, and disks that take long to build are built again.",
    @"Remove", @"Cancel", nil);
  NSError *error = nil;

  if (answer != NSAlertDefaultReturn)
    {
      return;
    }
  if (![resources removeDownloads: &error])
    {
      NSRunAlertPanel(@"Could Not Remove the Disks", @"%@", @"OK", nil, nil,
                      [error localizedDescription]);
    }
  [self refresh];
}
@end
