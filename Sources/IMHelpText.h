/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>

/* Renders the small, well-formed HTML of upstream's help texts.  What is
   meant for the web or iOS apps only, drawings and scripts are left out. */
NSAttributedString *IMHelpText(NSString *html);
