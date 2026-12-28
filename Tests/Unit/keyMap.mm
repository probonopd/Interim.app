/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <Foundation/Foundation.h>
#import "Testing.h"
#include "../../Sources/IMKeyMap.mm"
#include "../../Interim/cpp/Interim/input/KeyboardCharacters.cpp"

int main(void)
{
  @autoreleasepool
    {
      PASS(IMKeyForCharacter('a').code == static_cast<int>(AltoKey::A),
        "letters are Alto letters");
      PASS(IMKeyForCharacter('A').code == static_cast<int>(AltoKey::A),
        "shifted letters are the same key");
      PASS(IMKeyForCharacter('!').code == static_cast<int>(AltoKey::DIGIT_1),
        "a shifted digit is the digit key");
      PASS(IMKeyForCharacter('"').code == static_cast<int>(AltoKey::QUOTE),
        "a double quote is the quote key");
      PASS(IMKeyForCharacter(NSF1FunctionKey).code == static_cast<int>(AltoKey::BLANK_TOP),
        "F1 is the top blank key");
      PASS(IMKeyForCharacter(NSF5FunctionKey).kind == IMKeyKeyset
           && IMKeyForCharacter(NSF5FunctionKey).code == 0, "F5 is keyset key 0");
      PASS(IMKeyForCharacter(NSF9FunctionKey).code == 4, "F9 is keyset key 4");
      PASS(IMKeyForCharacter(0x20ac).kind == IMKeyNone, "other characters are no key");

      IMKey key;
      BOOL shift = YES;
      PASS(IMKeyTyped('/', &key, &shift) && key.code == static_cast<int>(AltoKey::SLASH)
           && !shift, "a slash needs no Shift on the Alto, even if it did here");
      PASS(IMKeyTyped('?', &key, &shift) && shift, "a question mark does");
      PASS(IMKeyTyped('~', &key, &shift) && key.code == static_cast<int>(AltoKey::DIGIT_6)
           && shift, "a tilde is Shift 6");
      PASS(IMKeyTyped('_', &key, &shift) && key.code == static_cast<int>(AltoKey::ARROW)
           && !shift, "an underline is the arrow key");
      PASS(!IMKeyTyped(' ', &key, &shift) && !IMKeyTyped('\r', &key, &shift)
           && !IMKeyTyped(0x20ac, &key, &shift), "the rest goes by its key");
    }
  return 0;
}
