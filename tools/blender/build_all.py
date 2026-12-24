"""Dựng mọi asset: blender --background --factory-startup --python build_all.py -- [tên ...]"""
import os
import sys
import time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import animals
import archer
import beasts
import bogland
import crags
import deadwood
import draugr
import emberland
import emberrocks
import flora
import foods
import frost_altar
import gear
import homestead
import jotunn
import loot
import oldtrees
import plants
import props
import shield
import shrines
import shrubs
import stones
import trees
import viking
import weapons
import wolf

FAMILIES = (trees, oldtrees, plants, shrubs, flora, stones, crags, deadwood, weapons, shield, viking, draugr, archer, wolf, props, homestead, foods, loot, animals, beasts, jotunn, frost_altar, shrines, bogland, emberland, emberrocks, gear)
# Ngân sách tam giác theo docs/CONTRACTS.md: (tối đa cho mesh chính, tối đa cho lod1).
BUDGET = {"jotunn": 6000, "frost_stone": 500, "frost_altar": 700, "frost_crystals": 200, "shrine_fire": 620, "shrine_frost": 620, "shrine_storm": 620, "volva": 700, "viking": 22000, "axe": 400, "staff": 400, "shield": 400, "draugr": 2200, "gear": 4000, "tool_shovel": 400, "tool_pickaxe": 400, "tool_spear": 400, "tool_hand_torch": 400, "tool_bow": 400, "tool_iron_sword": 400, "tool_iron_axe": 400, **{"animal_" + k: 2700 for k in (*animals.SPEC, *beasts.SPEC)}, "skeleton_archer": 2200, "ice_wolf": 1500, "arrow": 80,
          "hearth": 700, "homestead": 460, "shelter": 1600, "furs": 500, "table": 500, "trophy": 700,
         **{"food_" + k: 200 for k in ("meat", "honey", "soup", "mead", "mushroom", "berries", "grilled_meat", "grilled_fish", "hunter_stew", "berry_pie",
                                      "healing_potion", "frost_potion", "night_potion", "antidote")}, "pine_a": 500, "pine_b": 500, "birch_a": 500,
          "grass_a": 16, "fern_a": 16, "flowers_a": 16, "heather_a": 16, "moonbell_a": 16, "glowcap_a": 220, "rock_a": 200, "rock_b": 200,
          "pine_young": 180, "pine_old": 700, "pine_bent": 420, "bush_a": 70, "bush_b": 70, "broom_a": 60, "juniper_a": 80, "tallgrass_a": 24, "bilberry_a": 24,
          "log_a": 300, "stump_a": 300, "stump_pine": 120, "stump_birch": 120, **{"item_" + k: 200 for k in ("wood", "stone", "resin", "bone", "rune_fire", "rune_frost", "rune_storm", "giant_heart")}, "cliff_a": 260, "rocks_a": 260, "runestone": 500,
          "ruin_pillar": 500, "ruin_arch": 500, "standing_stone": 500,
          "bog_tree": 900, "drowned_birch": 420, "reed_a": 24, "cattail_a": 16, "bogcotton_a": 16, "marshlight_a": 16, "lily_a": 24, "giantcap_a": 560,
          "palm_a": 460, "tamarisk_a": 70, "thorn_a": 60, "stipa_a": 24, "desertbloom_a": 16, "emberaloe_a": 60,
          "redarch_a": 300, "redspire_a": 220, "redrock_a": 240, "basalt_a": 340, "emberstone_a": 230, "ribs_a": 760, "bogstone_a": 310}
LOD1_BUDGET = 60


def main():
    table = {k: f for fam in FAMILIES for k, f in fam.BUILD.items()}
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    failed = [n for n in names if n not in table]
    for name in [n for n in (names or table) if n in table]:
        t = time.time()
        info = table[name]()
        for node, parts in info["tris"].items():
            n, cap = sum(parts.values()), LOD1_BUDGET if node == "lod1" else BUDGET[name]
            print(f"[{'OK' if n <= cap else 'VUOT'}] {name}/{node}: {n}/{cap} tam giac {parts}")
            if n > cap:
                failed.append(f"{name}/{node}")
        print(f"     hop {info['min']} .. {info['max']}  {info['clips'] or ''}  {time.time() - t:.1f}s")
    if failed:
        sys.exit("Loi: " + ", ".join(failed))


main()
