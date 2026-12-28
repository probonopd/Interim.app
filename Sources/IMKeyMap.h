/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

/* What a key of a PC keyboard stands for on the Alto. */
typedef NS_ENUM(NSInteger, IMKeyKind) {
  IMKeyNone,
  IMKeyAlto,   /* code: AltoKey */
  IMKeyKeyset  /* code: 0 to 4 */
};

typedef struct {
  IMKeyKind kind;
  int code;
} IMKey;

/* "character" is -charactersIgnoringModifiers of a key event, so that the
   user's own keyboard layout decides where the letters are. */
IMKey IMKeyForCharacter(unichar character);
/* A character that was typed, whatever keys of the user's layout made it:
   the Alto key it is on, and whether the Alto needs Shift for it.  NO for
   what the Alto has no printing key for. */
BOOL IMKeyTyped(unichar character, IMKey *key, BOOL *shifted);
/* AltoKey codes of the keys no PC keyboard labels. */
int IMAltoShift(void);
int IMAltoRightShift(void);
int IMAltoControl(void);
int IMAltoLineFeed(void);
int IMAltoLock(void);
int IMAltoBlankTop(void);
int IMAltoBlankMiddle(void);
int IMAltoBlankBottom(void);

#ifdef __cplusplus
}
#endif
