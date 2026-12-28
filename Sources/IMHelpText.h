/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Renders the small, well-formed HTML of upstream's help texts.  What is
   meant for the web or iOS apps only, drawings and scripts are left out. */
NSAttributedString *IMHelpText(NSString *html);

/* A section of links to what the makers of a program said about it, from the
   entries of one demo in Help/interviews.json, or "" for none. */
NSString *IMInterviewsHTML(NSArray *sources);

/* For a text view that shows help: opens its links in the web browser. */
id <NSTextViewDelegate> IMLinkOpener(void);

#ifdef __cplusplus
}
#endif
