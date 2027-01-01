<h1 align="center">GonkastUI</h1>

<p align="center">A complete interface for World of Warcraft, for Retail (12.1) and WoW Forever (1.60.1).</p>

<p align="center">
<a href="https://github.com/Gonkast/GonkastUI/releases/latest"><b>Download</b></a> ·
<a href="https://github.com/Gonkast/GonkastUI/blob/main/.github/GUIDE.md">Guide</a> ·
<a href="https://github.com/Gonkast/GonkastUI/issues">Report a problem</a>
</p>

![GonkastUI in the game](.github/hero.jpg)

<p align="center"><sub>Nameplates layout, Walnut skin. The snow on the frames comes from the Skycoat addon.</sub></p>

Unit frames, nameplates, action bars, cast bars, minimap, quest tracker, chat, bags, bank, merchants, mail, loot, tooltips and character window, all drawn as one piece. Pick a layout and a skin the first time you log in, and play. Every part has its own switch, so you can keep only the ones you like.

It is still a beta: raids, arena and controllers need more testing.

## Install

1. Download the `GonkastUI` zip from the [latest release](https://github.com/Gonkast/GonkastUI/releases/latest). Do not use *Code > Download ZIP*: its folder has another name and the game does not load it.
2. Close the game. If you are updating, delete the old `GonkastUI` folder. Your settings are kept.
3. Unzip it into the `AddOns` folder of your game:
   - Retail: `World of Warcraft\_retail_\Interface\AddOns`
   - WoW Forever: `World of Warcraft\_forever_\Interface\AddOns`
4. Start the game. A welcome window helps you choose. After that, `/gui` opens the options.

## Six layouts

| | |
|---|---|
| ![Classic layout](.github/layout-classic.jpg)<br>**Classic.** You at the bottom, your target at the top. | ![Split layout](.github/layout-split.jpg)<br>**Split.** One frame for both: you on the left half, your target on the right. |
| ![Corners layout](.github/layout-corners.jpg)<br>**Corners.** You at the bottom left, your target at the top right. The center stays clear. | ![Nameplates layout](.github/layout-plates.jpg)<br>**Nameplates.** Your frame stays by your character, and your target's by its nameplate. |
| ![Blizzard Modern layout](.github/layout-modern.jpg)<br>**Blizzard Modern.** Everything where the game puts it today, with our art. | ![Blizzard Classic layout](.github/layout-legacy.jpg)<br>**Blizzard Classic.** Your frame and your target's at the top left, as it always was. |

Change it in `/gui`, Look. To move and resize the pieces, type `/gui edit`.

## Seven skins

![Walnut, Black Iron, Dwarf Mountaineer and Astrolabe](.github/skins.png)

Rexxar, Hunter and Winter are not recommended for now. They still work, but they may be redone.

![Rexxar Beastmaster, Hunter Survival and Winter Veil](.github/skins-more.png)

## In a fight

![A fight in the Split layout: the buttons answer, the enemy half leaves and the interface hides](.github/combat.gif)

Every button answers when you use it. When the enemy dies, its half of the frame leaves, and with Explorer Mode the whole interface steps aside until you need it again.

## Everything in `/gui`

Point at anything to see a picture of what it does. You can also search an option by name.

## What is inside

![The four views of the bags: all together, by type, list and categories](.github/bags.jpg)

**Four views for your bags,** one click away, with your favorites first. The bank, the merchants and the mail have their own windows, in the same style.

| | |
|---|---|
| ![Character window beside the bags](.github/character.jpg)<br>**Character.** Click a slot and what fits there fans out beside it, the best first, with what you gain and lose. | ![World map](.github/map.jpg)<br>**World map and quests.** Your quests beside the map, not over it, and those of your zone first in the tracker. |

- **Nameplates:** your debuffs with their time, enemy casts, and in a group a color that tells you who the enemy is after.
- **Party and raid:** your heals on each member with the time left, the healers' mana and a damage meter.
- **Cooldowns:** your important spells at both sides of your character, in rings that fill again. Shamans also get a totem bar.
- **Travel:** Explorer Mode hides the interface until you need it, and a radial menu has your favorites, mounts and emotes.
- **Stories:** the camera frames your conversations, and the words of the NPCs show in soft, centered text.

The [guide](https://github.com/Gonkast/GonkastUI/blob/main/.github/GUIDE.md) explains every part.

## With a controller

In WoW Forever, turn on the game's own controller interface and GonkastUI joins in, with nothing to set up: bars, bags, character, quests, chat and a radial menu. ConsolePort works too. The buttons are in the [guide](https://github.com/Gonkast/GonkastUI/blob/main/.github/GUIDE.md#with-a-controller-wow-forever).

## Works with

| Addon | Together with GonkastUI |
|---|---|
| Questie | Its quests, levels and distances in our tracker |
| Bartender4 | Its bars take the place of ours and hide with the rest |
| Masque | A *GonkastUI* skin for the buttons of other addons |
| ConsolePort | A bar with your controller buttons on it |
| Action Combat Mode | It drives the camera and the target; ours step aside |
| DialogueUI, Spoken and Birdy | Same camera, same style for what they say |
| Waypoint UI, Pathlab and TomTom | Ctrl-click a quest to set the way there (in Forever, with Questie) |
| Skycoat, OpenMap Minimap and Titanview | Snow on our frames, and their map inside our ring |
| Improved Forever: Fishing and Camp | The rest of our interface steps back while you fish or sit by the fire |
| Need and Plumber | You choose who shows the loot |

If you prefer another addon for a part, ours steps aside: Sorted or W2UI for the bags, W2UI for the character window, Postal or TradeSkillMaster for the mail, Glass or Glassy for the chat.

## Commands to start with

| Command | What it does |
|---|---|
| `/gui` | Opens the options |
| `/gui welcome` | Opens the welcome window again |
| `/gui edit` | Edit Mode: drag the pieces, resize them, choose when each one shows, and keep or share your own layouts |
| `/gui test party` | Made-up units to see the interface; also `raid`, `arena`, `boss` and `off` |
| `/gui explorer on` | Hides the interface while you travel; `off` keeps it in view |
| `/gui report` | A text to copy when something does not work |

The rest are in the [guide](https://github.com/Gonkast/GonkastUI/blob/main/.github/GUIDE.md#commands).

## Report a problem

1. If you can, make it happen again, then type `/gui report`.
2. Write what happened on the first line, press Select all and then Ctrl+C.
3. Paste it in a [new issue](https://github.com/Gonkast/GonkastUI/issues/new). A screenshot helps.

Your character and realm names are left out, and nothing is sent on its own.

## Credits

GonkastUI would not exist without the work of other authors. Thank you all.

### Addons it is based on

* [AzeriteUI](https://github.com/GoldpawsStuff/AzeriteUI5) by Daniel Troko and Lars Norberg: the module architecture, HUD techniques and visual language GonkastUI is built on. Wouldn't exist without it.
* [AzeriteUI JuNNeZ Edition](https://github.com/JuNNeZ/AzeriteUI5-JuNNeZ-Edition) by JuNNeZ: the Midnight-compatible fork GonkastUI was first built on. `Core/Private.lua` is based on its code (MIT, (c) 2026 Lars Norberg and Jonas "JuNNeZ" Andersen).

| Addon | Authors | What GonkastUI takes from it |
|---|---|---|
| [Glass](https://github.com/mixxorz/Glass) and Glass Forever | Mitchel Cabuloy (mixxorz) and Nelson Abrantes (Rethz) | The chat engine, adapted. MIT: `Components/Chat/Glass/LICENSE` |
| [Plumber](https://github.com/Peterodox/Plumber) | Peterodox and Raenore | The look and the feel of the options panel and Edit Mode: its artwork (`Media/Plumber`) and how its settings move. GPL-3.0 |
| MyCustomFrames | Gonkast | The previous addon: secret values, nameplates, cast bars and experience wheel |

### Ideas and techniques

| Addon | Authors | What |
|---|---|---|
| [Bartender4](https://github.com/Nevcairiel/Bartender4) | Hendrik "nevcairiel" Leppkes | How the action bars, the pet bar and the extra button work beside Blizzard's, without its code |
| DynamicCam | mpstark and LudiusMaximus | The dynamic camera |
| [CameraOverShoulderFix](https://github.com/LudiusMaximus/CameraOverShoulderFix) | LudiusMaximus | The camera offset of each race, used to center your frame. MIT: `Components/PlateHUD/LICENSE` |
| Sorted | Daft Vader | The idea of the list bag, without its code or artwork |
| Platynator, Plater and EllesmereUI | Their authors | Nameplate and cast bar techniques |
| Action Combat Mode | justice7ca and sampconrad | The method that makes your frame follow your character |
| [ConsolePort](https://github.com/seblindfors/ConsolePort) | Sebastian Lindfors | The controller bar uses its public API |

### Libraries

| Library | Authors |
|---|---|
| Ace3 and CallbackHandler | Ace3 team |
| LibStub | Kaelten, Cladhaire, ckknight, Mikk, Ammo, Nevcairiel and joshborke |
| LibActionButton and LibButtonGlow | Hendrik "nevcairiel" Leppkes |
| LibSharedMedia | Elkano |
| AceGUI-3.0-SharedMediaWidgets | Yssaril |
| LibEditMode | Adrian L Lange (p3lim) |
| LibEasing | Based on Robert Penner's equations and EmmanuelOga's work |
| lodash.wow | Daniel Moghimi and Mitchel Cabuloy |

Each library keeps its license in its folder, in its file header or in `LICENSE-THIRD-PARTY`.

## License

GNU General Public License v3.0: see [LICENSE](LICENSE). Work by other authors keeps its own license: see [LICENSE-THIRD-PARTY](LICENSE-THIRD-PARTY).
