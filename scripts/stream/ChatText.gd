class_name ChatText
extends RefCounted
## Username safety (spec section 13.4): every name that comes from chat goes
## through clean_name() before the game shows it anywhere.
##   - invisible and control characters are removed (zero-width spaces,
##     right-to-left tricks, "Zalgo" stacks of accents...)
##   - markup characters ([ ] < > { } \ `) are removed, so a name can never
##     turn into formatting
##   - spaces are tidied and the name is cut to a maximum length
##   - a name containing a blocked word is replaced by "a viewer"
## Blocked words are matched loosely: upper/lower case, spaces, dots and
## l33t-speak (4 = a, 3 = e, 0 = o, $ = s...) don't sneak past.
## Pure: no nodes, no autoloads (the tests use it directly).

## Characters that look like letters in l33t-speak.
const LEET: Dictionary[String, String] = {
	"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "9": "g",
	"@": "a", "$": "s", "!": "i", "|": "l", "+": "t",
}
const MARKUP: String = "[]<>{}\\`"


## The name to show for `raw`: tidy, short, and never offensive or broken.
static func clean_name(raw: String, max_length: int, blocked: PackedStringArray, fallback: String) -> String:
	var out := PackedStringArray()
	var last_space: bool = true
	for i: int in raw.length():
		var c: int = raw.unicode_at(i)
		if _is_invisible(c) or MARKUP.contains(String.chr(c)):
			continue
		if c == 32 or c == 9 or c == 0x3000 or c == 0xA0:
			if last_space:
				continue
			out.append(" ")
			last_space = true
			continue
		out.append(String.chr(c))
		last_space = false
	var name_text: String = "".join(out).strip_edges()
	if name_text.length() > max_length:
		name_text = name_text.substr(0, max_length).strip_edges()
	if name_text.is_empty() or is_blocked(name_text, blocked):
		return fallback
	return name_text


## True if `text` contains any blocked word (loosely matched, see above).
static func is_blocked(text: String, blocked: PackedStringArray) -> bool:
	if blocked.is_empty():
		return false
	var folded: String = fold(text)
	for word: String in blocked:
		var w: String = fold(word)
		if not w.is_empty() and folded.contains(w):
			return true
	return false


## Lower case, l33t letters turned back into letters, everything else that
## isn't a letter or digit dropped ("B.4-D w0rd" -> "badword").
static func fold(text: String) -> String:
	var out := PackedStringArray()
	var lower: String = text.to_lower()
	for i: int in lower.length():
		var ch: String = lower.substr(i, 1)
		if LEET.has(ch):
			out.append(LEET[ch])
			continue
		var c: int = lower.unicode_at(i)
		if (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c > 127:
			if not _is_invisible(c):
				out.append(ch)
	return "".join(out)


## "word1, word2  word3" -> ["word1", "word2", "word3"] (the Settings box).
static func parse_word_list(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for part: String in text.replace("\n", ",").replace(";", ",").split(",", false):
		var w: String = part.strip_edges()
		if not w.is_empty():
			out.append(w)
	return out


## "<b>hi</b> there" -> "hi there": some bridges send chat as web text (HTML).
## Only used to read "clean" / "dump" and commands; chat is never shown.
static func strip_tags(text: String) -> String:
	if not text.contains("<"):
		return text
	var out := PackedStringArray()
	var inside: bool = false
	for i: int in text.length():
		var ch: String = text[i]
		if ch == "<":
			inside = true
		elif ch == ">" and inside:
			inside = false
		elif not inside:
			out.append(ch)
	return "".join(out).replace("&amp;", "&").replace("&nbsp;", " ").strip_edges()


## The first number in a text ("3 roses" -> 3, "$5.00" -> 5, "1,000 KICKs"
## -> 1000), or `fallback` if there is none.
static func first_number(text: String, fallback: float) -> float:
	var digits: String = ""
	var seen_dot: bool = false
	for i: int in text.length():
		var ch: String = text[i]
		if ch >= "0" and ch <= "9":
			digits += ch
		elif ch == "." and not seen_dot and not digits.is_empty():
			digits += ch
			seen_dot = true
		elif ch == "," and not digits.is_empty():
			continue
		elif not digits.is_empty():
			break
	return digits.to_float() if not digits.is_empty() and digits != "." else fallback


## Control characters, invisible formatting marks and stacking accents.
static func _is_invisible(c: int) -> bool:
	return c < 32 or (c >= 127 and c <= 159) \
			or (c >= 0x0300 and c <= 0x036F) or (c >= 0x1AB0 and c <= 0x1AFF) \
			or (c >= 0x1DC0 and c <= 0x1DFF) or (c >= 0x20D0 and c <= 0x20FF) \
			or (c >= 0xFE20 and c <= 0xFE2F) \
			or c == 0xAD or c == 0x034F or c == 0x061C or c == 0x115F or c == 0x1160 \
			or (c >= 0x180B and c <= 0x180E) \
			or (c >= 0x200B and c <= 0x200F) or (c >= 0x202A and c <= 0x202E) \
			or (c >= 0x2060 and c <= 0x206F) or c == 0x3164 or c == 0xFEFF or c == 0xFFA0 \
			or (c >= 0xFFF0 and c <= 0xFFFF) or (c >= 0xE0000 and c <= 0xE007F)
