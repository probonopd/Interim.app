/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import "IMHelpText.h"

static NSString *IMDecodeEntities(NSString *text)
{
  if ([text rangeOfString: @"&"].location == NSNotFound)
    {
      return text;
    }
  static NSDictionary *named;
  if (named == nil)
    {
      named = @{ @"amp": @"&", @"lt": @"<", @"gt": @">", @"quot": @"\"",
                 @"apos": @"'", @"nbsp": @"\u00a0", @"mdash": @"\u2014",
                 @"ndash": @"\u2013", @"times": @"\u00d7", @"larr": @"\u2190",
                 @"rarr": @"\u2192", @"uarr": @"\u2191", @"darr": @"\u2193",
                 @"hellip": @"\u2026", @"middot": @"\u00b7" };
    }
  NSMutableString *out = [NSMutableString string];
  NSUInteger i = 0, length = [text length];

  while (i < length)
    {
      unichar c = [text characterAtIndex: i];
      NSRange end = c == '&'
        ? [text rangeOfString: @";" options: 0
                        range: NSMakeRange(i, MIN(length - i, 10))]
        : NSMakeRange(NSNotFound, 0);

      if (end.location == NSNotFound)
        {
          [out appendFormat: @"%C", c];
          i++;
          continue;
        }
      NSString *name = [text substringWithRange:
                               NSMakeRange(i + 1, end.location - i - 1)];
      NSString *value = [named objectForKey: name];
      if (value == nil && [name hasPrefix: @"#"])
        {
          unsigned int code = 0;
          NSString *digits = [name substringFromIndex: 1];
          if ([digits hasPrefix: @"x"])
            {
              [[NSScanner scannerWithString: [digits substringFromIndex: 1]]
                scanHexInt: &code];
            }
          else
            {
              code = (unsigned int)[digits intValue];
            }
          unichar u = (unichar)code;
          value = [NSString stringWithCharacters: &u length: 1];
        }
      if (value == nil)
        {
          [out appendString: @"&"];
          i++;
          continue;
        }
      [out appendString: value];
      i = end.location + 1;
    }
  return out;
}

static NSString *IMAttribute(NSString *tag, NSString *name)
{
  NSRange at = [tag rangeOfString: [name stringByAppendingString: @"=\""]];

  if (at.location == NSNotFound)
    {
      return nil;
    }
  NSUInteger start = NSMaxRange(at);
  NSRange end = [tag rangeOfString: @"\"" options: 0
                             range: NSMakeRange(start, [tag length] - start)];
  return end.location == NSNotFound ? nil
    : [tag substringWithRange: NSMakeRange(start, end.location - start)];
}

static NSString *IMEscape(NSString *text)
{
  text = [text stringByReplacingOccurrencesOfString: @"&" withString: @"&amp;"];
  text = [text stringByReplacingOccurrencesOfString: @"<" withString: @"&lt;"];
  return [text stringByReplacingOccurrencesOfString: @">" withString: @"&gt;"];
}

static NSString *IMLink(NSString *url, NSString *text)
{
  return [NSString stringWithFormat: @"<a href=\"%@\">%@</a>",
           IMEscape(url), IMEscape(text)];
}

NSString *IMInterviewsHTML(NSArray *sources)
{
  if ([sources count] == 0)
    {
      return @"";
    }
  NSMutableString *html = [NSMutableString
    stringWithString: @"<h3>From the people who made it</h3><ul>"];

  for (NSDictionary *source in sources)
    {
      NSMutableArray *links = [NSMutableArray array];
      NSString *transcript = [source objectForKey: @"transcript"];
      NSString *record = [source objectForKey: @"record"];
      id video = [source objectForKey: @"video"];
      id seconds = [source objectForKey: @"seconds"];

      if (transcript != nil)
        {
          NSArray *pages = [source objectForKey: @"pages"];

          for (NSNumber *page in pages)
            {
              [links addObject: IMLink(
                [NSString stringWithFormat: @"%@#page=%@", transcript, page],
                [NSString stringWithFormat: @"transcript page %@", page])];
            }
          if ([pages count] == 0)
            {
              [links addObject: IMLink(transcript, @"transcript")];
            }
        }
      if (record != nil)
        {
          [links addObject: IMLink(record, @"museum record")];
        }
      if ([video isKindOfClass: [NSString class]])
        {
          NSString *url = [NSString stringWithFormat:
                            @"https://www.youtube.com/watch?v=%@", video];
          NSString *label = @"video";

          if ([seconds isKindOfClass: [NSNumber class]])
            {
              int at = [seconds intValue];

              url = [url stringByAppendingFormat: @"&t=%ds", at];
              label = [NSString stringWithFormat: @"video at %d:%02d",
                                at / 60, at % 60];
            }
          [links addObject: IMLink(url, label)];
        }
      NSString *title = [source objectForKey: @"title"];
      NSNumber *year = [source objectForKey: @"year"];
      BOOL dated = [year isKindOfClass: [NSNumber class]]
        && [title rangeOfString: [year description]].length == 0;

      [html appendFormat: @"<li>%@%@: %@</li>", IMEscape(title),
        dated
          ? [NSString stringWithFormat: @" (%@)", year] : @"",
        [links componentsJoinedByString: @", "]];
    }
  [html appendString: @"</ul>"];
  return html;
}

@interface IMOpener : NSObject <NSTextViewDelegate>
@end

@implementation IMOpener
- (BOOL) textView: (NSTextView *)view clickedOnLink: (id)link
          atIndex: (NSUInteger)index
{
  if (![[NSWorkspace sharedWorkspace] openURL: link])
    {
      [[NSPasteboard generalPasteboard] declareTypes: @[NSStringPboardType]
                                               owner: nil];
      [[NSPasteboard generalPasteboard] setString: [link absoluteString]
                                          forType: NSStringPboardType];
      NSRunAlertPanel(@"No web browser could open the link",
        @"%@\n\nThe address has been copied.", @"OK", nil, nil,
        [link absoluteString]);
    }
  return YES;
}
@end

id <NSTextViewDelegate> IMLinkOpener(void)
{
  static IMOpener *opener;

  if (opener == nil)
    {
      opener = [[IMOpener alloc] init];
    }
  return opener;
}

@interface IMHelpRenderer : NSObject
{
@public
  NSMutableAttributedString *out;
  NSMutableArray *open;    /* one dictionary for each element that is open */
  BOOL space;              /* a space is owed before the next word */
  NSMutableArray *counters;
}
@end

@implementation IMHelpRenderer

/* Ends the paragraph, so that the next text starts on a new line. */
- (void) newBlock
{
  NSString *text = [out string];

  space = NO;
  /* A heading right after a list marker stays on its line. */
  if ([text length] > 0 && ![text hasSuffix: @"\n"] && ![text hasSuffix: @"\t"])
    {
      [out appendAttributedString:
             [[NSAttributedString alloc] initWithString: @"\n"]];
    }
}

- (NSDictionary *) attributes
{
  BOOL bold = NO, mono = NO;
  float size = [NSFont systemFontSize];
  float indent = 0;
  NSColor *color = [NSColor textColor];
  NSURL *link = nil;

  for (NSDictionary *element in open)
    {
      bold = bold || [[element objectForKey: @"bold"] boolValue];
      mono = mono || [[element objectForKey: @"mono"] boolValue];
      indent += [[element objectForKey: @"indent"] floatValue];
      link = [element objectForKey: @"link"] ?: link;
      if ([element objectForKey: @"color"] != nil)
        {
          color = [element objectForKey: @"color"];
        }
    }
  NSFont *font = mono ? [NSFont userFixedPitchFontOfSize: size]
    : bold ? [NSFont boldSystemFontOfSize: size] : [NSFont systemFontOfSize: size];
  NSMutableParagraphStyle *style =
    [[NSParagraphStyle defaultParagraphStyle] mutableCopy];
  [style setFirstLineHeadIndent: indent];
  [style setHeadIndent: indent];
  [style setParagraphSpacing: 4];
  /* The default stops are so close that "2." can jump to the second one. */
  [style setTabStops: @[[[NSTextTab alloc] initWithType: NSLeftTabStopType
                                             location: indent + 20]]];

  NSMutableDictionary *attributes = [@{ NSFontAttributeName: font,
    NSForegroundColorAttributeName: color,
    NSParagraphStyleAttributeName: style } mutableCopy];
  if (link != nil)
    {
      [attributes setObject: link forKey: NSLinkAttributeName];
      [attributes setObject: @(NSUnderlineStyleSingle)
                     forKey: NSUnderlineStyleAttributeName];
      [attributes setObject: [NSColor colorWithCalibratedRed: 0.1 green: 0.25
                                                        blue: 0.7 alpha: 1]
                     forKey: NSForegroundColorAttributeName];
    }
  return attributes;
}

- (void) append: (NSString *)text
{
  [out appendAttributedString: [[NSAttributedString alloc]
    initWithString: text attributes: [self attributes]]];
}

/* HTML collapses white space. */
- (void) text: (NSString *)raw
{
  NSCharacterSet *blank = [NSCharacterSet whitespaceAndNewlineCharacterSet];
  NSArray *words = [raw componentsSeparatedByCharactersInSet: blank];
  BOOL first = YES;

  if ([raw length] > 0 && [blank characterIsMember: [raw characterAtIndex: 0]])
    {
      space = YES;
    }
  for (NSString *word in words)
    {
      if ([word length] == 0)
        {
          continue;
        }
      NSString *line = [out string];
      if ((space || !first) && [line length] > 0 && ![line hasSuffix: @"\n"]
          && ![line hasSuffix: @"\t"])
        {
          NSUInteger end = [out length];

          [self append: @" "];
          /* The space before a link is not part of it. */
          if (end > 0 && [out attribute: NSLinkAttributeName atIndex: end - 1
                             effectiveRange: NULL] == nil
              && [out attribute: NSLinkAttributeName atIndex: end
                 effectiveRange: NULL] != nil)
            {
              NSRange at = NSMakeRange(end, 1);

              [out removeAttribute: NSLinkAttributeName range: at];
              [out removeAttribute: NSUnderlineStyleAttributeName range: at];
            }
        }
      [self append: IMDecodeEntities(word)];
      first = NO;
      space = NO;
    }
  if ([raw length] > 0
      && [blank characterIsMember: [raw characterAtIndex: [raw length] - 1]])
    {
      space = YES;
    }
}
@end

NSAttributedString *IMHelpText(NSString *html)
{
  static NSSet *blocks, *hidden, *empty;
  if (blocks == nil)
    {
      blocks = [NSSet setWithObjects: @"p", @"h1", @"h2", @"h3", @"h4", @"ul",
                 @"ol", @"li", @"div", @"figure", @"details", @"summary",
                 @"table", @"tr", @"section", @"body", nil];
      hidden = [NSSet setWithObjects: @"head", @"style", @"script", @"svg", nil];
      empty = [NSSet setWithObjects: @"br", @"hr", @"img", @"meta", @"link",
                 @"input", @"rect", @"path", nil];
    }
  IMHelpRenderer *r = [[IMHelpRenderer alloc] init];
  r->out = [[NSMutableAttributedString alloc] init];
  r->open = [NSMutableArray array];
  r->counters = [NSMutableArray array];

  /* The help is written for upstream's own apps.  Name the keys and panels
     that exist here. */
  NSArray *rewrites = @[
    @[@"Option+click (Alt+click)", @"Alt+click"],
    @[@"Option+click", @"Alt+click"],
    @[@", or its panel in the iOS app", @""]];
  for (NSArray *rewrite in rewrites)
    {
      html = [html stringByReplacingOccurrencesOfString: rewrite[0]
                                             withString: rewrite[1]];
    }

  NSUInteger i = 0, length = [html length];
  int hiddenDepth = 0;

  while (i < length)
    {
      NSRange lt = [html rangeOfString: @"<" options: 0
                                 range: NSMakeRange(i, length - i)];
      if (lt.location == NSNotFound)
        {
          lt.location = length;
        }
      if (lt.location > i && hiddenDepth == 0)
        {
          [r text: [html substringWithRange: NSMakeRange(i, lt.location - i)]];
        }
      if (lt.location >= length)
        {
          break;
        }
      BOOL comment = [html length] - lt.location >= 4
        && [[html substringWithRange: NSMakeRange(lt.location, 4)] isEqualToString: @"<!--"];
      NSRange gt = [html rangeOfString: comment ? @"-->" : @">" options: 0
                                 range: NSMakeRange(lt.location, length - lt.location)];
      if (gt.location == NSNotFound)
        {
          break;
        }
      i = NSMaxRange(gt);
      NSString *tag = [html substringWithRange:
                              NSMakeRange(lt.location + 1, gt.location - lt.location - 1)];
      if (comment || [tag hasPrefix: @"!"])
        {
          continue;
        }
      BOOL closing = [tag hasPrefix: @"/"];
      if (closing)
        {
          tag = [tag substringFromIndex: 1];
        }
      BOOL selfClosed = [tag hasSuffix: @"/"];
      NSString *name = [[[tag componentsSeparatedByCharactersInSet:
                          [NSCharacterSet characterSetWithCharactersInString: @" \n\t/"]]
                          firstObject] lowercaseString];

      if (closing)
        {
          NSDictionary *element = [r->open lastObject];
          if (element == nil)
            {
              continue;
            }
          BOOL was = [[element objectForKey: @"hidden"] boolValue];
          [r->open removeLastObject];
          if (was)
            {
              hiddenDepth--;
              continue;
            }
          if ([name isEqualToString: @"ol"] || [name isEqualToString: @"ul"])
            {
              [r->counters removeLastObject];
            }
          if (hiddenDepth == 0 && [blocks containsObject: name])
            {
              [r newBlock];
            }
          continue;
        }
      if ([name isEqualToString: @"br"] && hiddenDepth == 0)
        {
          [r append: @"\n"];
          r->space = NO;
        }
      if (selfClosed || [empty containsObject: name])
        {
          continue;
        }

      NSString *cls = IMAttribute(tag, @"class");
      BOOL drop = [hidden containsObject: name]
        || [cls isEqualToString: @"onlyWeb"] || [cls isEqualToString: @"onlyIOS"];
      NSMutableDictionary *element = [NSMutableDictionary dictionary];

      if (hiddenDepth == 0 && !drop && [blocks containsObject: name])
        {
          [r newBlock];
        }
      if (drop)
        {
          [element setObject: @YES forKey: @"hidden"];
          hiddenDepth++;
        }
      NSString *href = [name isEqualToString: @"a"]
        ? IMAttribute(tag, @"href") : nil;
      if ([href hasPrefix: @"https://"] || [href hasPrefix: @"http://"])
        {
          NSURL *url = [NSURL URLWithString: IMDecodeEntities(href)];
          if (url != nil)
            {
              [element setObject: url forKey: @"link"];
            }
        }
      if ([name hasPrefix: @"h"] && [name length] == 2)
        {
          [element setObject: @YES forKey: @"bold"];
        }
      if ([name isEqualToString: @"summary"])
        {
          [element setObject: @YES forKey: @"bold"];
        }
      /* Upstream's buttons read "Type <code>...</code>": only the code is
         typed. */
      if ([name isEqualToString: @"code"] || [name isEqualToString: @"samp"]
          || [name isEqualToString: @"kbd"])
        {
          [element setObject: @YES forKey: @"mono"];
        }
      if ([name isEqualToString: @"b"] || [name isEqualToString: @"strong"])
        {
          [element setObject: @YES forKey: @"bold"];
          if ([cls isEqualToString: @"red"])
            {
              [element setObject: [NSColor colorWithCalibratedRed: 0.7 green: 0.1
                                    blue: 0.1 alpha: 1] forKey: @"color"];
            }
          else if ([cls isEqualToString: @"yellow"])
            {
              [element setObject: [NSColor colorWithCalibratedRed: 0.6 green: 0.45
                                    blue: 0 alpha: 1] forKey: @"color"];
            }
          else if ([cls isEqualToString: @"blue"])
            {
              [element setObject: [NSColor colorWithCalibratedRed: 0.1 green: 0.25
                                    blue: 0.7 alpha: 1] forKey: @"color"];
            }
        }
      if ([name isEqualToString: @"ol"] || [name isEqualToString: @"ul"])
        {
          [r->counters addObject: [NSMutableArray arrayWithObject:
            [name isEqualToString: @"ol"] ? @1 : @0]];
          [element setObject: @16 forKey: @"indent"];
        }
      [r->open addObject: element];
      if ([name isEqualToString: @"li"] && hiddenDepth == 0 && !drop)
        {
          NSMutableArray *counter = [r->counters lastObject];
          int n = [[counter firstObject] intValue];
          if (n > 0)
            {
              [r append: [NSString stringWithFormat: @"%d.\t", n]];
              [counter replaceObjectAtIndex: 0 withObject: @(n + 1)];
            }
          else
            {
              [r append: @"\u2022\t"];
            }
          r->space = NO;
        }
    }
  return r->out;
}
