class_name TwitchIrc
extends RefCounted
## Reads Twitch chat lines (IRC with "tags"). A line looks like:
##   @bits=100;display-name=Bob :bob!bob@bob.tmi.twitch.tv PRIVMSG #chan :Cheer100 dump it
## parse() splits it into { tags, prefix, command, params, text }.
## Pure: no nodes, no network (the TwitchAdapter does the connecting).


static func parse(line: String) -> Dictionary:
	var tags: Dictionary = {}
	var out: Dictionary = {"tags": tags, "prefix": "", "command": "", "params": PackedStringArray(), "text": ""}
	var rest: String = line.strip_edges()
	if rest.begins_with("@"):
		var sp: int = rest.find(" ")
		if sp < 0:
			return out
		for kv: String in rest.substr(1, sp - 1).split(";", false):
			var eq: int = kv.find("=")
			if eq < 0:
				tags[kv] = ""
			else:
				tags[kv.substr(0, eq)] = unescape_tag(kv.substr(eq + 1))
		rest = rest.substr(sp + 1).strip_edges()
	if rest.begins_with(":"):
		var sp: int = rest.find(" ")
		if sp < 0:
			return out
		out["prefix"] = rest.substr(1, sp - 1)
		rest = rest.substr(sp + 1).strip_edges()
	var colon: int = rest.find(" :")
	var head: String = rest if colon < 0 else rest.substr(0, colon)
	if colon >= 0:
		out["text"] = rest.substr(colon + 2)
	var parts: PackedStringArray = head.split(" ", false)
	if parts.is_empty():
		return out
	out["command"] = parts[0]
	out["params"] = parts.slice(1)
	return out


## Tag values escape a few characters: \s = space, \: = ;, \\ = \.
static func unescape_tag(value: String) -> String:
	if not value.contains("\\"):
		return value
	var out := PackedStringArray()
	var i: int = 0
	while i < value.length():
		var ch: String = value.substr(i, 1)
		if ch == "\\" and i + 1 < value.length():
			var nx: String = value.substr(i + 1, 1)
			match nx:
				"s":
					out.append(" ")
				":":
					out.append(";")
				"\\":
					out.append("\\")
				"r":
					out.append("\r")
				"n":
					out.append("\n")
				_:
					out.append(nx)
			i += 2
			continue
		if ch != "\\":
			out.append(ch)
		i += 1
	return "".join(out)


## "bob!bob@bob.tmi.twitch.tv" -> "bob".
static func login_of(prefix: String) -> String:
	var bang: int = prefix.find("!")
	return prefix if bang < 0 else prefix.substr(0, bang)
