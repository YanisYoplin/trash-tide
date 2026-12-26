class_name Economy
extends RefCounted
## The money math (spec section 8.2) and number formatting, in one place.
## Everything here is a pure function, so the headless tests can check it.

# Whole-number division that rounds down is used on purpose in this file.
@warning_ignore_start("integer_division")

const SUFFIXES: PackedStringArray = ["K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No"]


## Coins for one recycled piece:
##   type value x recycler multiplier x skill multipliers x combo multiplier
## `recycler_multiplier` is the Recycler's own multiplier times its shop
## upgrades (Premium Sorting). Skills arrive in Phase 4; until then they're 1.
static func coins_for_piece(trash: TrashType, recycler_multiplier: float,
		skill_multiplier: float = 1.0, combo_multiplier: float = 1.0) -> float:
	return trash.value * recycler_multiplier * skill_multiplier * combo_multiplier


## Don't hide a starter's fractional coins or abbreviate big combo payouts.
## Round for display only, after adding the payments, never per piece.
static func format_bonus(coins: float) -> String:
	var cents: int = roundi(coins * 100.0)
	if cents == 0 and coins > 0.0:
		return "<0.01"
	var whole: String = group_digits(cents / 100)
	return whole if cents % 100 == 0 else "%s.%02d" % [whole, cents % 100]


## Upgrade price at level n: base x growth^n (the shop; see Progress.price).
static func upgrade_cost(base_cost: float, growth: float, level: int) -> float:
	return base_cost * pow(growth, float(level))


## Big friendly numbers: 1,234 -> 12.3K -> 4.56M -> 7.89B -> 1.23T.
static func format_big(value: float) -> String:
	var v: float = absf(value)
	var sign_text: String = "-" if value < 0.0 else ""
	if v < 10000.0:
		return sign_text + group_digits(int(floor(v)))
	var tier: int = 0
	while v >= 1000.0 and tier < SUFFIXES.size():
		v /= 1000.0
		tier += 1
	# Three significant digits, always rounded DOWN (never show more than you have).
	var text: String
	if v < 10.0:
		text = "%.2f" % (floor(v * 100.0) / 100.0)
	elif v < 100.0:
		text = "%.1f" % (floor(v * 10.0) / 10.0)
	else:
		text = "%d" % int(floor(v))
	return sign_text + text + SUFFIXES[tier - 1]


## 621594 -> "621,594".
static func group_digits(n: int) -> String:
	var digits: String = str(absi(n))
	var out: String = ""
	var count: int = 0
	for i: int in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out


## Exact "% cleaned" with 4 decimals, computed with whole numbers so it never
## rounds up: 999,999 of 1,000,000 shows 99.9999%, not 100.0000%.
static func format_percent(removed: int, total: int) -> String:
	if total <= 0:
		return "100.0000%"
	# Whole-number division always rounds down (fits easily in 64-bit numbers).
	var ten_thousandths: int = clampi(removed, 0, total) * 1000000 / total
	return "%d.%04d%%" % [ten_thousandths / 10000, ten_thousandths % 10000]
