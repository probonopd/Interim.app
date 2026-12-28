/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <AppKit/AppKit.h>

#import "IMKeyMap.h"

#include "input/AltoKey.hpp"
#include "input/KeyboardCharacters.hpp"

static IMKey alto(AltoKey key)
{
  return { IMKeyAlto, static_cast<int>(key) };
}

IMKey IMKeyForCharacter(unichar c)
{
  static const AltoKey letters[] = {
    AltoKey::A, AltoKey::B, AltoKey::C, AltoKey::D, AltoKey::E, AltoKey::F,
    AltoKey::G, AltoKey::H, AltoKey::I, AltoKey::J, AltoKey::K, AltoKey::L,
    AltoKey::M, AltoKey::N, AltoKey::O, AltoKey::P, AltoKey::Q, AltoKey::R,
    AltoKey::S, AltoKey::T, AltoKey::U, AltoKey::V, AltoKey::W, AltoKey::X,
    AltoKey::Y, AltoKey::Z
  };
  static const AltoKey digits[] = {
    AltoKey::DIGIT_0, AltoKey::DIGIT_1, AltoKey::DIGIT_2, AltoKey::DIGIT_3,
    AltoKey::DIGIT_4, AltoKey::DIGIT_5, AltoKey::DIGIT_6, AltoKey::DIGIT_7,
    AltoKey::DIGIT_8, AltoKey::DIGIT_9
  };
  /* Shifted characters of a US keyboard, which the Alto reads as Shift and
     the key below them. */
  static NSString *const shifted = @")!@#$%^&*(";
  NSRange digit;

  if (c >= 'a' && c <= 'z')
    {
      return alto(letters[c - 'a']);
    }
  if (c >= 'A' && c <= 'Z')
    {
      return alto(letters[c - 'A']);
    }
  if (c >= '0' && c <= '9')
    {
      return alto(digits[c - '0']);
    }
  digit = [shifted rangeOfString: [NSString stringWithCharacters: &c length: 1]];
  if (digit.location != NSNotFound)
    {
      return alto(digits[digit.location]);
    }
  switch (c)
    {
      case ' ': return alto(AltoKey::SPACE);
      case '.': case '>': return alto(AltoKey::PERIOD);
      case ',': case '<': return alto(AltoKey::COMMA);
      case '\'': case '"': return alto(AltoKey::QUOTE);
      case '\\': case '|': return alto(AltoKey::BACKSLASH);
      case '/': case '?': return alto(AltoKey::SLASH);
      case '=': case '+': return alto(AltoKey::PLUS);
      case '-': case '_': return alto(AltoKey::MINUS);
      case ';': case ':': return alto(AltoKey::SEMICOLON);
      case '[': case '{': return alto(AltoKey::LEFT_BRACKET);
      case ']': case '}': return alto(AltoKey::RIGHT_BRACKET);
      case 27: return alto(AltoKey::ESC);
      case '\t': case 25: return alto(AltoKey::TAB);
      case '\r': case '\n': case NSEnterCharacter: return alto(AltoKey::RETURN);
      case 8: case 127: return alto(AltoKey::BS);
      case NSDeleteFunctionKey: return alto(AltoKey::DEL);
      case NSLeftArrowFunctionKey: return alto(AltoKey::ARROW);
      case NSDownArrowFunctionKey: return alto(AltoKey::LF);
      case NSF1FunctionKey: return alto(AltoKey::BLANK_TOP);
      case NSF2FunctionKey: return alto(AltoKey::BLANK_MIDDLE);
      case NSF3FunctionKey: return alto(AltoKey::BLANK_BOTTOM);
      case NSF4FunctionKey: return alto(AltoKey::LOCK);
      default: break;
    }
  if (c >= NSF5FunctionKey && c <= NSF9FunctionKey)
    {
      return { IMKeyKeyset, static_cast<int>(c - NSF5FunctionKey) };
    }
  return { IMKeyNone, 0 };
}

BOOL IMKeyTyped(unichar c, IMKey *key, BOOL *shifted)
{
  /* The emulator's own table, which pasting uses too.  Space has the same
     meaning with Shift, and Shift must stay as it is held. */
  static const KeyboardCharacters characters;

  if (c <= ' ' || !characters.isTypable(c))
    {
      return NO;
    }
  *key = alto(characters.keyOf(c));
  *shifted = characters.isShifted(c);
  return YES;
}

int IMAltoShift(void) { return static_cast<int>(AltoKey::SHIFT_LEFT); }
int IMAltoRightShift(void) { return static_cast<int>(AltoKey::SHIFT_RIGHT); }
int IMAltoControl(void) { return static_cast<int>(AltoKey::CTRL); }
int IMAltoLineFeed(void) { return static_cast<int>(AltoKey::LF); }
int IMAltoLock(void) { return static_cast<int>(AltoKey::LOCK); }
int IMAltoBlankTop(void) { return static_cast<int>(AltoKey::BLANK_TOP); }
int IMAltoBlankMiddle(void) { return static_cast<int>(AltoKey::BLANK_MIDDLE); }
int IMAltoBlankBottom(void) { return static_cast<int>(AltoKey::BLANK_BOTTOM); }
