/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>
#import "IMResources.h"

extern NSString *const IMPrefWholeScale;   /* BOOL */
extern NSString *const IMPrefCRT;          /* BOOL: the screen looks like the tube */
extern NSString *const IMPrefColorMouse;   /* BOOL: the mouse buttons are colored */
extern NSString *const IMPrefHidePointer;  /* BOOL */
extern NSString *const IMPrefSound;        /* BOOL */
extern NSString *const IMPrefRest;         /* BOOL: slow an idle Alto */
extern NSString *const IMPrefDeskSounds;   /* BOOL */
extern NSString *const IMPrefDesk;         /* BOOL: the desk beside the Alto */
extern NSString *const IMPrefControlKey;   /* "control" or "alternate" */
extern NSString *const IMPrefAltClick;     /* BOOL: Alt and click is YELLOW */
extern NSString *const IMPrefInterface;
extern NSString *const IMPrefStation;    /* "" for automatic */
/* Posted when a preference changed. */
extern NSString *const IMPreferencesChanged;

void IMRegisterDefaults(void);

@interface IMPreferences : NSObject
- (instancetype) initWithResources: (IMResources *)resources;
- (void) show: (id)sender;
/* The files on disk changed. */
- (void) refresh;
@end
