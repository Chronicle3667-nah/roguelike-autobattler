class_name Mutation
extends RefCounted
## GDD Mutation rules: sacrifice 2 monsters to get a new one that keeps its
## own passive and inherits the full passive of one of the two at random.
## Offers: element AND class both from the pair's 4 traits, rarity between
## the two, at the lower form of the two (Mythicals have one form).


## The pair's elements and classes (each list holds 1 or 2 values).
static func trait_pool(a: MonsterData, b: MonsterData) -> Dictionary:
	var elements: Array[GameEnums.Element] = [a.element]
	if b.element != a.element:
		elements.append(b.element)
	var classes: Array[GameEnums.MonsterClass] = [a.monster_class]
	if b.monster_class != a.monster_class:
		classes.append(b.monster_class)
	return {"elements": elements, "classes": classes}


static func offer_form(a: MonsterData, b: MonsterData) -> int:
	return mini(a.form, b.form)


## Every monster the pair can be mutated into.
static func candidates(a: MonsterData, b: MonsterData) -> Array[MonsterData]:
	var pool := trait_pool(a, b)
	var low := mini(a.rarity, b.rarity)
	var high := maxi(a.rarity, b.rarity)
	var form := offer_form(a, b)
	var result: Array[MonsterData] = []
	for monster in GameData.monsters:
		if not monster.summonable or monster.rarity < low or monster.rarity > high:
			continue
		if not pool.elements.has(monster.element) or not pool.classes.has(monster.monster_class):
			continue
		if monster.form == form or monster.rarity == GameEnums.Rarity.MYTHICAL:
			result.append(monster)
	return result


## `count` different offers, avoiding `avoid` (the last offers) when the
## pool is big enough so a reroll shows new monsters.
static func roll_offers(a: MonsterData, b: MonsterData, count: int, rng: RandomNumberGenerator, avoid: Array[MonsterData] = []) -> Array[MonsterData]:
	var pool := candidates(a, b)
	var fresh := pool.filter(func(m: MonsterData) -> bool: return not avoid.has(m))
	if fresh.size() >= count:
		pool.assign(fresh)
	var result: Array[MonsterData] = []
	while result.size() < count and not pool.is_empty():
		result.append(pool.pop_at(rng.randi() % pool.size()))
	return result


## Which sacrificed form's passive is inherited: [inherited, other]. 50 / 50
## (a monster without a passive can't pass one on).
static func roll_inheritance(a: MonsterData, b: MonsterData, rng: RandomNumberGenerator) -> Array[MonsterData]:
	var first := a
	if a.passive == null or (b.passive != null and rng.randf() < 0.5):
		first = b
	var result: Array[MonsterData] = [first, b if first == a else a]
	return result


## Trait pool (icons, names on hover), rarity range and form stars, as
## bbcode for the station preview.
static func pool_text(a: MonsterData, b: MonsterData) -> String:
	var pool := trait_pool(a, b)
	var low := mini(a.rarity, b.rarity)
	var high := maxi(a.rarity, b.rarity)
	var rarity := GameEnums.rarity_name(low) if low == high else "%s to %s" % [GameEnums.rarity_name(low), GameEnums.rarity_name(high)]
	var form := offer_form(a, b)
	return "Pool: %s · %s · %s" % [Readable.traits_bb(pool.elements, pool.classes), rarity, Readable.stars_bb(form, form)]


## One side of the 50 / 50 preview: the passive a sacrificed monster passes on.
static func passive_bbcode(source: MonsterData) -> String:
	if source.passive == null:
		return "[b]%s[/b]\nNo passive to pass on." % source.display_name
	return "[color=#b48cff]50%%[/color]  [b]%s's passive[/b]\n[b]%s[/b]\n%s" % [source.display_name, source.passive.display_name, Readable.format(source.passive.description)]
