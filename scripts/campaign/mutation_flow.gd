class_name MutationFlow
extends RefCounted
## The steps after a mutation is confirmed (shop Mutate station and the
## Unstable Lab event): the sacrifice ritual screen offers monsters from the
## pair's trait pool (free rerolls if any); after Take the inherited passive
## is rolled 50 / 50 and shown, the new monster joins and the sacrificed
## monsters' gear goes to the backpack.


## Returns the new mutated monster. `host` is the screen the ritual covers.
static func run(first: MonsterInstance, second: MonsterInstance, offer_count: int, rerolls: int, host: Node, dialog: ChoiceDialog) -> MonsterInstance:
	var ritual := MutationRitual.open_over(host, first.data, second.data, offer_count, rerolls)
	var picked: MonsterData = await ritual.wait_for_pick()
	var inheritance := Mutation.roll_inheritance(first.data, second.data, RunState.rng)
	var returned := RunState.mutate(first, second, picked, inheritance[0], inheritance[1])
	await ritual.reveal(picked, inheritance[0])
	for piece in returned:
		await GearIntake.receive(piece, dialog)
	return RunState.roster.units.back()


## Free rerolls from the Library "Free mutation reroll" perk.
static func perk_rerolls() -> int:
	return MetaProgress.perk_levels[MetaProgress.PERK_MUTATION_REROLL]
