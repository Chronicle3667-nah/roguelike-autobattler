class_name BalanceConfig
extends Resource
## Run-wide balancing numbers. Values marked "GDD" come from the design
## document (most from its Balance page, confirmed 2026-12-15); the rest are
## placeholder starting points for balancing.

@export_group("Gold")
## GDD.
@export var starting_gold: int = 10
## GDD: each run starts with the leader at this level for free.
@export var starting_leader_level: int = 2
## GDD: Gold per kill (round 5: normal enemies give none).
@export var gold_per_kill: int = 0
@export var gold_per_elite_kill: int = 3
@export var gold_per_boss_kill: int = 6
## GDD round 5: fixed Gold when a node is cleared, by act (index 0 = act 1).
## Battle events (Ambush) pay like a Battle, an elite Ambush like an Elite.
@export var battle_node_gold: PackedInt32Array = PackedInt32Array([12, 20, 28])
@export var elite_node_gold: PackedInt32Array = PackedInt32Array([18, 28, 38])
@export var boss_node_gold: PackedInt32Array = PackedInt32Array([30, 40])
## GDD: Gold for each wave won (not on a draw or loss).
@export var wave_win_gold: int = 2
## GDD: cost of a Summoning Gate refresh or a wave reward reroll.
@export var refresh_cost: int = 2
## GDD: Gold to go from level N to N+1, index 0 = Lv 1 -> 2.
## Income target (GDD): about 14 Gold per normal node in act 1, 25 in act 2,
## 35 in act 3. Extra Gold should have sinks rather than lower income.
@export var leader_level_costs: PackedInt32Array = PackedInt32Array([4, 8, 12, 16, 20, 24, 28, 32, 36])
## GDD round 7 shop evolve Gold: Common Form 1 -> 2 and Form 2 -> 3.
## Combining 3 copies stays free.
@export var shop_evolve_common_prices: PackedInt32Array = PackedInt32Array([20, 35])
## GDD round 7: Rare base -> final form.
@export var shop_evolve_rare_price: int = 40
## GDD: shop gear prices by tier (index 0 = tier 1).
@export var shop_gear_prices: PackedInt32Array = PackedInt32Array([3, 7, 12])
## GDD: chance a shop offers a mutation item (Twist Serum or Graft Stone,
## 50/50) in one of its gear offer slots.
@export var shop_item_chance: float = 0.25
## GDD: shop price of a mutation item.
@export var shop_item_price: int = 6
## GDD: Gold a mutation item sells for.
@export var item_sell_price: int = 3

@export_group("Healing items")
## GDD item bag: healing items carried, apart from the gear backpack.
@export var item_bag_size: int = 3
## GDD Potion: share of max HP healed on one monster.
@export var potion_heal: float = 0.5
## GDD Revive Ember: share of max HP a fallen monster comes back with.
@export var revive_hp: float = 0.5
## GDD Mending Mist: share of max HP healed on one row, or on the whole team.
@export var mist_row_heal: float = 0.25
@export var mist_team_heal: float = 0.15
## GDD odds of a shop's healing slot and a healing reward choice:
## Potion, Mending Mist, Revive Ember.
@export var healing_odds: PackedFloat32Array = PackedFloat32Array([0.6, 0.25, 0.15])
## GDD: chance that one node reward choice is a healing item.
@export var reward_healing_chance: float = 0.25
## GDD: Special shop discount.
@export var special_shop_discount: float = 0.25

@export_group("Training")
## GDD Training (Gold sink): +5% all stats per level, up to 3 levels per
## monster, at these Gold costs.
@export var training_costs: PackedInt32Array = PackedInt32Array([10, 15, 20])
@export var training_percent: float = 5.0

@export_group("Codex milestones")
## GDD: seeing this many monsters gives the matching Essence once.
@export var codex_seen_milestones: PackedInt32Array = PackedInt32Array([10, 25, 50])
@export var codex_seen_rewards: PackedInt32Array = PackedInt32Array([5, 10, 20])

@export_group("Gear sources")
## GDD: chance each node reward card is a component instead of a monster.
@export var reward_component_chance: float = 0.2
## GDD Treasure: chance the chest holds gear (else mutation items), and the
## chance a mutation item is also in it.
@export var treasure_gear_chance: float = 0.5
@export var treasure_item_chance: float = 0.2
## GDD boss chest (acts 1 and 2): chance one of its picks is a mutation item.
## Not a number in the GDD ("can be"): a starting value.
@export var boss_chest_item_chance: float = 0.5
## Not in the GDD ("some enemies"): chance a normal enemy wears a gear piece
## from act 2 (a component in act 2, a tier 2 piece in act 3).
@export var geared_enemy_chance: float = 0.2
## GDD: choices offered by gear picks (elite drop, boss chest, milestones, events).
@export var gear_pick_choices: int = 3

@export_group("Board")
## GDD: field cap by leader level, index 0 = Lv 1.
@export var field_cap_by_level: PackedInt32Array = PackedInt32Array([1, 2, 4, 5, 6, 8, 9, 10, 12, 12])
## GDD.
@export var bench_size: int = 8
## GDD: max gear per monster.
@export var gear_slots: int = 3
## GDD gear backpack: unequipped pieces the player can hold.
@export var backpack_size: int = 8
## GDD: leader bonus while in the Lv 10 special slot.
@export var special_slot_bonus_percent: float = 20.0

@export_group("Lives")
## GDD.
@export var starting_lives: int = 3
## GDD.
@export var max_lives_cap: int = 6
## GDD: Summoner Essence to continue at 0 lives (once per run).
@export var continue_cost: int = 5
## GDD: lives restored by continuing.
@export var continue_lives: int = 3

@export_group("Enemies")
## GDD: enemy Attack and HP grow by this fraction per node of campaign depth.
@export var enemy_scaling_per_depth: float = 0.04
## GDD: enemy count range of normal waves per act (min, max).
@export var enemy_count_by_act: Array[Vector2i] = [Vector2i(2, 4), Vector2i(4, 7), Vector2i(6, 10)]
## GDD: leader level a player is expected to have at each act boss.
## Enemy counts never exceed the field cap of that expected level.
@export var expected_leader_level_by_act: PackedInt32Array = PackedInt32Array([5, 8, 10])
## GDD: act 1 waves have at least this many enemies in row 1, and from row 3.
@export var act_1_min_enemies_row_1: int = 2
@export var act_1_min_enemies_from_row_3: int = 3
## GDD: act 1 enemy stat multiplier, from this row (0-based) on. Earlier act 1
## rows use normal stats and only Form 1 Common enemies.
@export var act_1_enemy_stat_multiplier: float = 1.15
@export var act_1_hard_from_row: int = 2
## GDD: enemy evolution chance = (depth - start) x per_depth, up to max.
@export var enemy_evolve_start_depth: int = 4
@export var enemy_evolve_per_depth: float = 0.05
@export var enemy_evolve_max: float = 0.5
## GDD: enemy rarity bonus per node of depth, up to the max.
@export var enemy_rarity_per_depth: float = 0.01
@export var enemy_rarity_max: float = 0.15
## GDD: Elite / act boss / final boss stat multipliers.
@export var elite_stat_multiplier: float = 1.6
@export var boss_stat_multiplier: float = 2.5
## GDD round 8: the act 1 boss is weaker than the act 2 boss (above).
@export var act_1_boss_stat_multiplier: float = 1.7
@export var final_boss_stat_multiplier: float = 3.5

@export_group("Battle")
## GDD: wave time limit in acts 1 and 2, and in act 3.
@export var wave_time_limit: float = 75.0
@export var final_act_wave_time_limit: float = 90.0
## Stats of Beast swarm summons relative to the original.
@export var beast_summon_stat_ratio: float = 0.4
## Leader ultimate bar: seconds to fill passively, and bonus per hit dealt / taken.
## (GDD: under review.)
## GDD round 6: the ultimate bar fills in 30 s on its own, +1% per leader
## hit, +2% per leader skill cast; the charge carries over between waves
## and nodes and resets only when used.
@export var ultimate_fill_seconds: float = 30.0
@export var ultimate_fill_per_hit: float = 0.01
@export var ultimate_fill_per_skill: float = 0.02
## GDD round 6: each leader level gives the leader +N% all stats over Lv 2.
@export var leader_level_stat_percent: float = 6.0
## GDD round 6 Threat score: enemy Attack and HP x(1 + N% x Threat), capped.
@export var threat_percent_per_point: float = 0.6
@export var threat_max_multiplier: float = 1.6
## GDD round 6: enemy HP multiplier for longer waves (Attack unchanged).
@export var enemy_hp_multiplier: float = 1.5
## GDD round 6: chance a geared enemy drops its piece, and drops per node.
@export var enemy_gear_drop_chance: float = 0.15
@export var enemy_gear_drops_per_node: int = 1
## GDD: default burn (percent of Attack per second) for skills that burn without a number.
@export var skill_burn_percent: float = 10.0
## GDD: default knockback in pixels (60 px is used for whole-field pushes).
@export var knockback_distance: float = 40.0
## GDD: seconds of stun immunity after a stun ends.
@export var stun_immunity_seconds: float = 1.5
## GDD soft caps: Defense above this counts half.
@export var defense_soft_cap: float = 60.0
## GDD soft caps: attack speed (attacks per second) above this counts half.
@export var attack_speed_soft_cap: float = 2.5

@export_group("Campaign")
## GDD: 3 acts per run.
@export var acts_per_run: int = 3
## GDD round 7, forms locked by act: chance a Common offered to the player
## (Gate, shops, node rewards, events) is Form 2, by act (index 0 = act 1).
## Common Form 3 and Rare final forms are never offered.
@export var common_form2_chance_by_act: PackedFloat32Array = PackedFloat32Array([0.0, 0.1, 0.2])
## GDD round 8: act 1 has no elite nodes in its first rows (the first can
## appear in row 4).
@export var act_1_rows_without_elites: int = 3
## GDD: rows of regular nodes before the boss row.
@export var rows_per_act: int = 7
## GDD round 7: up to 5 paths (one column each at most).
@export var map_columns: int = 5
@export var map_paths: int = 5

@export_group("Summoner Essence")
## GDD.
@export var essence_per_node: int = 1
## GDD.
@export var essence_per_act: int = 10

@export_group("Hub")
## GDD: Summoner Essence to unlock hub areas, in unlock order.
@export var area_unlock_costs: PackedInt32Array = PackedInt32Array([5, 8, 12, 15])
## GDD: Library "Extra life" perk: cost of each level (max lives up to 6).
@export var extra_life_perk_costs: PackedInt32Array = PackedInt32Array([5, 8, 12])
## GDD: Library "Forge capacity" perk: cost of each +1 Blacksmith capacity level.
@export var forge_perk_costs: PackedInt32Array = PackedInt32Array([4, 6, 8])
## GDD: Library "Research capacity" perk: cost of each +1 Research Center capacity level.
@export var research_perk_costs: PackedInt32Array = PackedInt32Array([4, 6, 8])
## GDD: Library "Free first refresh per node" perk (one level).
@export var free_refresh_perk_costs: PackedInt32Array = PackedInt32Array([10])
## GDD: Library "Fair price" perk (shop prices -10%, one level).
@export var fair_price_perk_costs: PackedInt32Array = PackedInt32Array([12])
@export var fair_price_discount: float = 0.1
## GDD: Library "Essence bonus" perk (+20% Summoner Essence, one level).
@export var essence_bonus_perk_costs: PackedInt32Array = PackedInt32Array([15])
@export var essence_bonus_percent: float = 20.0
## GDD: Library "Free mutation reroll" perk: cost of each +1 free reroll level (max 3).
@export var mutation_reroll_perk_costs: PackedInt32Array = PackedInt32Array([4, 6, 8])

## GDD: Blacksmith starting capacity.
@export var base_blacksmith_capacity: int = 3
## GDD: Research Center starting capacity.
@export var base_research_capacity: int = 3
## GDD: Research Center capacity cost per monster by rarity (Common, Rare, Mythical).
@export var research_cost_by_rarity: PackedInt32Array = PackedInt32Array([1, 2, 3])

@export_group("Mutation")
## GDD round 7: a mutation costs the two sacrificed monsters' prices added.
## Common by form (1 / 2 / 3), Rare by form (base / final), Mythical.
@export var mutation_common_prices: PackedInt32Array = PackedInt32Array([15, 25, 35])
@export var mutation_rare_prices: PackedInt32Array = PackedInt32Array([25, 45])
@export var mutation_mythical_price: int = 60
## GDD: at most this many mutations per shop.
@export var mutations_per_shop: int = 2
## GDD: monsters offered by a shop mutation and by the Unstable Lab event.
@export var mutation_offers: int = 3
@export var unstable_lab_offers: int = 2
## GDD: each Training raises the inherited passive's numbers by this percent (up to +30%).
@export var mutation_training_percent: float = 10.0
## Not in the GDD ("some elites"): chance an elite is mutated, from act 2.
@export var mutant_elite_chance: float = 0.3


## GDD round 7: Gold to evolve `monster` one form in the shop (before
## discounts).
@export_group("Act hazards")
## Act hazards (Chronicle 2026-12-23, trial): each act's element brings a
## battlefield hazard, shown before it lands and hitting both teams; units
## of the act's element ignore it. Placeholder numbers for the bot runs.
@export var hazards_enabled: bool = true
## First act (0 = act 1) with hazards; act 1 has none so players learn the board.
@export var hazard_first_act: int = 1
## Warning time before every hazard lands.
@export var hazard_warning_seconds: float = 1.5
## Fire, Eruption vents: every N s, one vent on each half.
@export var vent_interval: float = 8.0
@export var vent_radius: float = 34.0
@export var vent_damage_percent: float = 6.0  # % of max HP
## Water, Rising tide: every N s a wave over one team's frontline.
@export var tide_interval: float = 12.0
@export var tide_attack_speed_percent: float = -30.0
@export var tide_seconds: float = 3.0
## Wind, Gusts: every N s down one row; ranged units there lose range.
@export var gust_interval: float = 10.0
@export var gust_range_percent: float = -40.0
@export var gust_seconds: float = 3.0
## Earth, Rockfall: every N s one boulder on each half.
@export var rockfall_interval: float = 10.0
@export var rockfall_radius: float = 30.0
@export var rockfall_damage_percent: float = 5.0  # % of max HP
@export var rockfall_stun_seconds: float = 1.0
## Thunder, Lightning: every N s a strike on one unit, chaining once.
@export var lightning_interval: float = 10.0
@export var lightning_damage_percent: float = 6.0  # % of max HP
@export var lightning_chain_percent: float = 50.0  # of the first hit
@export var lightning_chain_range: float = 90.0


func shop_evolve_price(monster: MonsterData) -> int:
	if monster.rarity == GameEnums.Rarity.RARE:
		return shop_evolve_rare_price
	return shop_evolve_common_prices[clampi(monster.form - 1, 0, shop_evolve_common_prices.size() - 1)]


## GDD round 7: one sacrificed monster's share of a mutation's price.
func mutation_price(monster: MonsterData) -> int:
	match monster.rarity:
		GameEnums.Rarity.RARE:
			return mutation_rare_prices[clampi(monster.form - 1, 0, mutation_rare_prices.size() - 1)]
		GameEnums.Rarity.MYTHICAL:
			return mutation_mythical_price
	return mutation_common_prices[clampi(monster.form - 1, 0, mutation_common_prices.size() - 1)]
