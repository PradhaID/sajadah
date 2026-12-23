# 0016: What the waqf signs mean

Date: 24 December 2026. Status: accepted; not reviewed by an ustadz.

## Context

`/waqf` named the signs only by their letters, because nobody had supplied explanations. The owner wrote them in Indonesian on 2026-12-24 and asked for colours as in a traffic light.

## Decision

- **One text for both:** `internal/web/waqf.json` holds the owner's Indonesian text, an English translation of it, and each sign's advice. The app has a copy in `mobile/lib/content/waqf_text.dart`, made with `UPDATE_WAQF=1 go test ./internal/web -run TestWaqfText`; the same test compares them.
- **Colours** go from red (must stop) through orange, yellow and lime to green (do not stop). Saktah is blue, as it is neither. Each colour always comes with its words. They are in `app.css` and `guide.dart`.
- **Not on the mushaf pages.** There a colour always means a tajweed rule, and red and green are already two of them.
- **Small sin (U+06DC):** the text prints it 7 times. In 2:245 and 7:69 it stands on a letter and is about how that letter is read, so it is not listed as saktah. The text writes stop signs after a space, which tells them apart. 69:28 is listed, beside the four places the explanation speaks of.

## For the reviewer

- The whole of `waqf.json`, above all the reason given for waqaf lazim ("karena maknanya sudah tuntas") and the colour of mutlaq.
- **The name of لا (U+06D9).** The owner wrote "La Washal", which literally says not to join, the opposite of the rule. The page says "La Waqfa (Waqaf Mamnu')", chosen by Claude. The owner will ask the ustadz.
- **Saktah (U+06DC).** The note under it is Claude's, from general knowledge and not from a recorded source. The owner will ask the ustadz whether these are right: the four places are 18:1, 36:52, 75:27 and 83:14; at 69:28 saktah is one of two allowed readings when joining; at 2:245 and 7:69 the small sin means the sad is read as sin.
