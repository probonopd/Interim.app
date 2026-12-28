/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMMenus.h"
#import "IMKeyMap.h"

static NSMenuItem *add(NSMenu *menu, NSString *title, SEL action, NSString *key)
{
  return (NSMenuItem *)[menu addItemWithTitle: title action: action keyEquivalent: key];
}

static NSMenu *submenu(NSMenu *parent, NSString *title)
{
  NSMenu *menu = [[NSMenu alloc] initWithTitle: title];
  NSMenuItem *item = add(parent, title, NULL, @"");

  [parent setSubmenu: menu forItem: item];
  return menu;
}

/* An item whose tag carries a value for its action. */
static void tagged(NSMenu *menu, NSString *title, SEL action, int tag)
{
  [add(menu, title, action, @"") setTag: tag];
}

NSMenu *IMMainMenu(void)
{
  NSMenu *main = [[NSMenu alloc] initWithTitle: @"Interim"];
  NSMenu *menu;

  menu = submenu(main, @"Interim");
  add(menu, @"About Interim", @selector(orderFrontStandardAboutPanel:), @"");
  [menu addItem: [NSMenuItem separatorItem]];
  add(menu, @"Preferences...", @selector(showPreferences:), @",");
  [menu addItem: [NSMenuItem separatorItem]];
  add(menu, @"Hide Interim", @selector(hide:), @"h");
  add(menu, @"Quit Interim", @selector(terminate:), @"q");

  menu = submenu(main, @"File");
  add(menu, @"New Demo...", @selector(showLauncher:), @"n");
  add(menu, @"Save Screenshot...", @selector(saveScreenshot:), @"s");
  add(menu, @"Save Printed Pages as PDF...", @selector(savePrintedPages:), @"p");
  [menu addItem: [NSMenuItem separatorItem]];
  add(menu, @"Close", @selector(performClose:), @"w");

  menu = submenu(main, @"Edit");
  add(menu, @"Copy", @selector(copy:), @"c");
  add(menu, @"Paste", @selector(paste:), @"v");
  add(menu, @"Select All", @selector(selectAll:), @"a");

  menu = submenu(main, @"Alto");
  add(menu, @"Look Closer", @selector(toggleClose:), @"l");
  add(menu, @"Pause", @selector(togglePause:), @".");
  add(menu, @"Power Off", @selector(togglePower:), @"");
  add(menu, @"Restart Demo", @selector(restartDemo:), @"r");
  [menu addItem: [NSMenuItem separatorItem]];
  NSMenu *speed = submenu(menu, @"Speed");
  tagged(speed, @"Real Alto", @selector(chooseSpeed:), 1);
  tagged(speed, @"Twice as Fast", @selector(chooseSpeed:), 2);
  tagged(speed, @"Four Times as Fast", @selector(chooseSpeed:), 4);
  tagged(speed, @"As Fast as Possible", @selector(chooseSpeed:), 40);
  [menu addItem: [NSMenuItem separatorItem]];
  NSMenuItem *commands = add(menu, @"Type Command", NULL, @"");
  [menu setSubmenu: [[NSMenu alloc] initWithTitle: @"Type Command"] forItem: commands];
  [commands setTag: 1000];

  menu = submenu(main, @"Keys");
  tagged(menu, @"Line Feed", @selector(pressKey:), IMAltoLineFeed());
  tagged(menu, @"Lock", @selector(pressKey:), IMAltoLock());
  tagged(menu, @"Top Blank Key", @selector(pressKey:), IMAltoBlankTop());
  tagged(menu, @"Middle Blank Key", @selector(pressKey:), IMAltoBlankMiddle());
  tagged(menu, @"Bottom Blank Key (Swat)", @selector(pressKey:), IMAltoBlankBottom());
  add(menu, @"Abort (Shift Swat)", @selector(pressAbort:), @"");
  [menu addItem: [NSMenuItem separatorItem]];
  tagged(menu, @"Click RED Button", @selector(clickButton:), 0);
  tagged(menu, @"Click YELLOW Button", @selector(clickButton:), 2);
  tagged(menu, @"Click BLUE Button", @selector(clickButton:), 1);

  menu = submenu(main, @"Window");
  add(menu, @"Minimize", @selector(performMiniaturize:), @"m");
  add(menu, @"Demos", @selector(showLauncher:), @"0");
  [NSApp setWindowsMenu: menu];

  menu = submenu(main, @"Help");
  add(menu, @"Using the Alto", @selector(showUsingAlto:), @"");
  add(menu, @"Steps of This Demo", @selector(showDemoHelp:), @"?");
  return main;
}
