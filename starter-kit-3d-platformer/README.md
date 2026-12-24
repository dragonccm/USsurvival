# Godot 4 3D Soulslike Game Template: Complete Action RPG Project

A third-person 3D action RPG template built with Godot 4. It combines a tutorial level and a second world with character combat, equipment, inventory, checkpoints, local save slots, enemy AI, and terrain editing tools.

![Gameplay screenshot](splashscreen.png)

## Features

### Character and combat

- Third-person character controller with mouse-controlled camera, smooth follow, camera obstruction handling, and zoom controls.
- Character built on the UAL standard model and animation set, with separate upper-body attacks and lower-body locomotion.
- Walk, jog, jump, double jump, roll, landing, hit reaction, and death animations.
- Stamina with HUD bar and icon. Rolling costs 20 stamina.
- Punch attacks with jab and cross combos.
- Sword combat with alternating regular attacks, regular and heavy combo unlocks, slash effects, and attack audio.
- Equipable shield with a held block pose. Shield blocking reduces attacks from regular enemies in front of the player.
- Air gliding with a character-attached rocket pack and jet trail.
- Health and stamina HUD bars, plus a death screen followed by checkpoint respawn.
- Selectable outfits, including the black outfit.

### Inventory and equipment

- Press **Tab** to open the inventory. The menu includes Inventory, Equipment, Skills, and Shop tabs, plus a 3D character preview.
- Inventory items use a three-column grid. Equipment has dedicated hand, throwable, and potion slots, with empty slots available for unequipping.
- Equip and switch owned items from the Equipment tab or with arrow keys. Equipment options are limited to three items per slot.
- Quick ability slots support drag-and-drop equipping.
- Items are defined through resources and registered in the item catalog. Current item types include coins, health potions, sword and shield gear, double jump, gliding/jetpack, punch and sword combos, and Molotovs.
- Chests can be configured with a reward item and quantity. Nearby chests show an **E** interaction prompt.
- Health potions use the consume animation and healing effect. Throwables use the overhand throw animation.

### Enemies and world progression

- Enemies detect and approach the player, attack at close range, take damage, play hit and death animations, and award configurable coin rewards.
- Regular and boss enemy types have configurable health, attack strength, and behavior settings.
- The tutorial is the starting level. Completing its second checkpoint displays a transition screen before loading **World 1**.
- Flag checkpoints save the respawn position. Death returns the player to the latest checkpoint.
- Coins and pickups collected after a checkpoint roll back on death; checkpointed collections stay collected.
- Save and Load menus provide multiple local save slots. Starting a new game resets its coins and checkpoint progress.

### World and effects

- Breakable bricks and block coins, including coin rewards from head hits.
- Molotov projectile with impact fire, a cylindrical damage area, and configurable fire lifetime. Characters inside the fire area take damage over time.
- Terrain sculpting and texture painting through the Low Poly Terrain editor plugin.
- Terrain object-paint brush for placing assets such as vegetation, with editor undo support.
- Main menu, pause menu, inventory menu, HUD, checkpoint display, and tutorial/death transition screens.

## Controls

| Input | Action |
| --- | --- |
| **WASD** | Move |
| **Mouse movement** | Rotate the third-person camera |
| **+ / -** | Zoom the camera |
| **Space** | Jump; double jump when unlocked and equipped |
| **Left Shift + direction** | Roll in the input direction |
| **Left mouse button** | Punch or attack with the equipped sword |
| **Right mouse button (hold)** | Block with an equipped shield |
| **Tab** | Open or close inventory |
| **Arrow keys** | Switch equipment options; in the inventory, cycle the selected equipment slot |
| **E** | Interact with a nearby chest; deploy the glider while airborne when equipped |
| **R** | Use the equipped potion |
| **G** | Throw the equipped throwable |
| **Esc** | Pause or close the current menu |

Some abilities and attacks require their item to be collected and equipped first. Gamepad movement, jump, camera, and zoom inputs are also present in the project input map.

## Getting started

1. Install **Godot 4.7 or newer**.
2. Open `project.godot` in Godot.
3. Let Godot finish importing assets and shaders.
4. Press **F5** or click **Run Project**. The configured startup scene is the main menu. Use **F6** to run the currently open scene in the editor.
5. Choose **New Game** to start the tutorial, or **Load Game** to select an existing local save slot.

## Project layout

| Path | Contents |
| --- | --- |
| `scenes/Menus/` | Main menu, pause menu, save slots, inventory menu, and equipment view |
| `scenes/main.tscn` | Tutorial level |
| `scenes/World1.tscn` | World 1 |
| `scenes/character.tscn` | Shared player character model, attachments, and effects |
| `objects/` | Chests, pickups, coins, platforms, projectiles, and world objects |
| `scripts/player.gd` | Player movement, combat, equipment, and ability logic |
| `scripts/inventory_menu.gd` | Inventory UI and item/equipment interactions |
| `scripts/item_catalog.gd`, `items/` | Item definitions and catalog |
| `scripts/game_save.gd` | Checkpoints, save slots, scene transitions, and respawning |
| `scripts/enemy_ai.gd`, `scripts/enemy.gd` | Enemy behavior and health |
| `addons/lowpolyterrain/` | Terrain editing and object-paint tools |
| `effects/`, `Vefects/` | Combat, fire, slash, and other visual effects |

## Customization

- **Items:** Create or edit a resource under `items/`, then register it in `scripts/item_catalog.gd`. Chest rewards use the item catalog.
- **Enemy stats:** Select an enemy scene instance and edit its exported settings in the Inspector, including type, health, attack strength, ranges, speed, and coin reward range.
- **Player outfits:** Add a `PlayerSkin` resource under `skins/` and add it to the player's available skins.
- **Checkpoints:** Add a checkpoint scene to a level and set its checkpoint ID and spawn offset in the Inspector.
- **Terrain:** Enable the Low Poly Terrain plugin in Project Settings, select a terrain manager, then use its sculpt, paint, or object brush controls.

---

## License – Jettblack Studio Commercial Use License

Copyright © 2026 Jettblack Studio. All rights reserved.

By purchasing or downloading this project, you are granted a non-exclusive, worldwide license to use, modify, and build upon this project for both personal and commercial purposes.

### You ARE allowed to:
- Use this project as a foundation for personal or commercial games.
- Modify, customize, and extend the source code.
- Create and publish commercial games using this project.
- Sell games developed using this template on platforms such as Steam, itch.io, Epic Games Store, and other marketplaces.
- Modify existing systems and create your own gameplay mechanics, assets, and features.

### You are NOT allowed to:
- Redistribute, resell, or share the original project files, source code, or template as a standalone product.
- Repackage this project or its modified version and sell it as another game development template, starter kit, or asset pack.
- Upload the original project files to public repositories or asset marketplaces for redistribution.
- Claim ownership of third-party assets included in this project.

### Third-Party Assets
---

Some assets included in this project are provided by third-party creators and are subject to their respective licenses. Their original licensing terms remain applicable. Commercial usage of those assets must comply with their respective licenses.

### Disclaimer
---

This project is provided "AS IS", without warranties of any kind. Jettblack Studio is not responsible for any damages, issues, or losses arising from the use of this project.

**You are free to create, modify, and commercially publish your own games using this template. Just don't redistribute or resell the template itself.**

Thank you for supporting Jettblack Studio! ❤️




## Credits and Assets used in this project

The project began with Kenney's 3D platformer starter kit. Its starter-kit code is distributed under the MIT License, and its included Kenney assets are CC0. Imported characters, animation, environment, UI, and VFX packs may have their own license terms; check the source pack license before redistributing those assets.

- Kenney's 3D platformer starter kit: https://kenney.nl/assets
- VEFECTS - FREE FIRE VFX for GODOT : https://vefects.com/
- Cozy UI Pack: https://dobo-ui.itch.io/
- Quaternius Cube World :https://quaternius.com/packs/cubeworldkit
- Quaternius Universal Animation Library 1 & 2:
	https://quaternius.com/packs/universalanimationlibrary 
	https://quaternius.com/packs/universalanimationlibrary2
