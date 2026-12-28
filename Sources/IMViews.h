/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMMetrics.h"

/* A label: plain, not editable, wrapping. */
static inline NSTextField *IMLabel(NSView *parent, NSRect frame, NSString *text)
{
  NSTextField *label = [[NSTextField alloc] initWithFrame: frame];

  [label setStringValue: text ?: @""];
  [label setBezeled: NO];
  [label setDrawsBackground: NO];
  [label setEditable: NO];
  [label setSelectable: NO];
  [parent addSubview: label];
  return label;
}

static inline NSButton *IMButton(NSView *parent, NSRect frame, NSString *title,
                                 id target, SEL action)
{
  NSButton *button = [[NSButton alloc] initWithFrame: frame];

  [button setTitle: title];
  [button setButtonType: NSMomentaryPushInButton];
  [button setBezelStyle: NSRoundedBezelStyle];
  [button setTarget: target];
  [button setAction: action];
  [parent addSubview: button];
  return button;
}

/* A window of the given content size, centered, kept when closed. */
static inline NSWindow *IMWindow(NSSize size, NSString *title, NSUInteger style)
{
  NSWindow *window = [[NSWindow alloc]
    initWithContentRect: NSMakeRect(0, 0, size.width, size.height)
              styleMask: style
                backing: NSBackingStoreBuffered
                  defer: NO];

  [window setTitle: title];
  [window setReleasedWhenClosed: NO];
  [window center];
  return window;
}
