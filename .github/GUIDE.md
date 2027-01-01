# GonkastUI guide

Everything GonkastUI does, part by part. To install it, see the [front page](https://github.com/Gonkast/GonkastUI).

- [Commands](#commands)
- [With a controller (WoW Forever)](#with-a-controller-wow-forever)
- [With a controller (ConsolePort)](#with-a-controller-consoleport)
- [Edit Mode](#edit-mode)
- [Cooldowns and totems](#cooldowns-and-totems)
- [Damage meter and raids](#damage-meter-and-raids)
- [Your health and mana text](#your-health-and-mana-text)
- [Your party's buffs and debuffs](#your-partys-buffs-and-debuffs)
- [Hunter pets (WoW Forever)](#hunter-pets-wow-forever)
- [Nameplates](#nameplates)
- [Bags, bank, merchants and mail](#bags-bank-merchants-and-mail)
- [Loot](#loot)
- [Dialogue](#dialogue)
- [Conversations and books](#conversations-and-books)
- [Quest tracker](#quest-tracker)
- [Minimap](#minimap)
- [Elite and rare targets](#elite-and-rare-targets)
- [Minimap badge](#minimap-badge)
- [World map](#world-map)
- [Map addons (Forever)](#map-addons-forever)
- [Bartender4 and Masque](#bartender4-and-masque)
- [Improved Forever: Fishing and Camp (Forever)](#improved-forever-fishing-and-camp-forever)
- [Questie (Forever)](#questie-forever)
- [Action Combat Mode](#action-combat-mode)
- [Report a problem](#report-a-problem)

## Commands

| Command | What it does |
|---|---|
| `/gui` or `/gui options` | Opens the options panel: eight topics on the left, their settings in one list in the middle, and on the right a picture of what you point at, with what it does. *Look* has the six layouts and the seven skins. You can also search an option by name. Edit Mode and Test mode are the buttons at the bottom left; Profiles and Help, the tabs below. It also has a key binding in Options > Keybindings > AddOns, and an entry in the addon compartment by the minimap (click: options, right-click: Edit Mode) |
| `/gui welcome` | The welcome window, in three steps: pick a layout; then the skin, the bars, the casts and what hides while you travel; then the extras, and try it with Edit Mode or a made-up raid. A picture of the screen shows each choice. Nothing changes until the end. It opens on its own the first time; also in Options, Profiles, Help |
| `/gui edit` | Edit Mode: drag the HUD pieces and resize them with the mouse wheel. Click one to see its card: position, size, opacity and when it shows. `/gui edit reset` puts them all back. See [Edit Mode](#edit-mode). Everything moves in every layout. Blizzard Modern and Blizzard Classic are made for it; in the others, moving pieces takes you out of the layout's design, and *Reset all* brings it back. Pick what to see (Solo, Party, Dungeon boss, Raid, Arena, or Everything for the busiest screen, with samples of what is usually empty) and show a grid if you want; pieces snap to each other and to the grid |
| `/gui report` | Opens a text to copy when something does not work (see Report a problem) |
| `/gui status` | Client, secure snippets and the state of each module, with the reason |
| `/gui on <module>` / `/gui off <module>` | Turns a module on or off (then `/reload`) |
| `/gui force <module>` | Starts it even if MyCustomFrames/Bartender4 are active (run it again to respect them) |
| `/gui reset` | Clears the settings of the current profile (then `/reload`) |
| `/gui scale 60-120` | Size of the whole HUD in % (90 by default), applied at once. Also in Options, Look, Size & shadows |
| `/gui font` | Live text style: `outline` or `soft`; font `friz`, `morpheus`, `arial`, `skurri`; color `parchment`, `gold`, `bone`, `white`; `bigger` / `smaller` / `default` (or `+` / `-`); opacity with a number from 60 to 100 (`/gui font 90`); `s` cycles the styles and `p` the colors. `/gui color` does the same |
| `/gui skin` | Skin: `walnut` (wood, the main one), `iron` (black iron), `dwarf` (Dwarf Mountaineer), `rexxar` (Rexxar Beastmaster), `astrolabe` (Astrolabe), `hunter` (Hunter Survival) or `winter` (Winter Veil). Rexxar, Hunter and Winter are not recommended for now: they still work, but they may be redone. Also in Options, Look, Skin. Needs `/reload` |
| `/gui layout` | HUD layout: `classic` (target at the top, default), `split` (the right side of your frame is the target), `plates` (your frame follows your character and the target's sits on its nameplate; right-click the frame for the menu, Alt + right-click in combat; shoulder camera that follows the enemy) or `corners` (you at the bottom left, the target mirrored at the top right with its portrait; shoulder camera). Two more place everything where the game does, with our art: `modern` (your frame and your target's on each side of the bars) and `legacy` (both at the top left). They have three bars, a side bar, a long experience bar and the menu, bags and gold in the corner. Needs `/reload` |
| `/gui bars` | Action bar: `paged` (8 buttons with pages, default), `stacked` (the game's bars, each one your way: up to eight, plus pet and stances), `dynamic` (hold Shift, Ctrl or mouse button 4 or 5 to show another bar; with a controller, hold LT, LB, RT or RB) or `pad` (like `paged`, played with a controller; for ConsolePort, not for the game's own controller interface). Needs `/reload` |
| `/gui radial` | Radial menu shape: `arc` (default, above your bars) or `crown` (a small circle in the center) |
| `/gui combo` | Combo / class points: `gems` (default) or `classic` (diamonds). Needs `/reload` |
| `/gui castfill` | `on`: the cast runs over the health bar (yours and the target's), with no separate bar. `off` (default): normal cast bar. Also in Options, Frames, You & your target |
| Alt + mouse wheel | Changes the action bar page ("Paged" mode) with the mouse anywhere, also in combat. Over the bar, the wheel alone is enough |
| `/gchat` | Chat options (Glass Forever engine inside GonkastUI: tabs, edit box, messages, whispers, history). The chat only starts with Glass and Glassy disabled. To keep it on screen at all times: `/gui`, Chat, Messages, *Always visible* |
| `/gui test` | Made-up units to check the interface: `party`, `boss`, `raid`, `arena`, `all`, `loot`, `dialogue` or `off` |
| `/gui explorer` | Explorer Mode (hides the HUD while you explore): `on`, `off`, `show` (everything visible until you reload) or `auto`. What is hidden and what brings it back is set in `/gui`, Travel. It comes back in combat, with a target you can attack, and in dungeons, raids, battlegrounds and arenas; once the last boss is dead it hides again. Your target always shows; in the `split` layout your whole frame comes with it, and your buffs beside it show when you point at them. `/gui fade` does the same |
| `/gui allies` | Friendly nameplates: `name` (class-colored name only) or `bar` (full bar); with no argument it toggles |
| `/gui camera` | Centered dynamic camera: `on` / `off` (restores your previous camera); with no argument it toggles |
| `/gui bags` | Opens or closes the bag window (also with B), with four views (buttons at the top, or `/gui`, Windows, Bags): all together, by type, as a list or with a column of categories; `scale <0.6-1.4>` changes its size and `reset` puts it back in place. It does not start if Sorted is enabled |

`/gonkastui` does the same as `/gui`.

## With a controller (WoW Forever)

Turn on the game's own controller interface and GonkastUI joins in, with nothing to set up. Its bar, windows and cursor follow the controller; touch the keyboard and everything goes back to normal. Buttons are named as on an Xbox controller: the icons on screen match yours.

| Button | What it does |
|---|---|
| Menu | Opens the radial menu: point with the right stick and release. Inside, left is your favorites, right the GonkastUI options, up emotes, and B closes it |
| LT, RT or both | Another action bar while you hold them |
| LB + RB, then left or right | Changes the page of the bar |
| LB + RB + B | Bags |
| LB + RB + up | Your quests: move with the D-pad. A focuses one, X opens it, Y has more, B leaves |
| LB + RB + down | The chat: write with a keyboard. A sends, X picks the channel, LB / RB change tabs, the right stick scrolls, B leaves |
| LB / RB | Targets an ally / an enemy |
| Y, with a target | Its menu |
| B | Cancels your spell; with nothing to cancel, clears the target |

In the GonkastUI windows (bags, bank, merchants, mail, character, loot, options and the welcome window):

| Button | What it does |
|---|---|
| D-pad | Moves the cursor |
| A / X | Chooses / uses (X on a piece of gear or an item in your bags uses it) |
| Y | On an item in your bags: split, favorite, link or destroy. On a merchant's item sold in stacks: how many to buy |
| Right stick | Scrolls |
| LT / RT | Previous / next window |
| View | Lets go of the window so you can play, and takes it back |
| B | Closes it |

- In combat the buttons stay with the game, so the cursor is put away.
- The controller has its own spell slots, apart from the keyboard ones. Place spells there from the spellbook, with *Edit Action Bars*: it shows your four sets at once, one row each (no trigger, LT, RT and both).
- In the chat, commands that cast or target (`/cast`, `/target`) need Enter on the keyboard: the game does not let an addon send them.
- Explorer Mode has its own rules with a controller: hold LB + RB to see the interface; your bar also shows with a target.

`/gui`, Profiles, Controls lists them. With ConsolePort on, the next section applies instead.

## With a controller (ConsolePort)

The controller bar is `/gui bars pad` ("Controller" in Options): the same 8 buttons as `paged`, each showing the controller button that casts it. The buttons and modifiers are the ones set in ConsolePort; if you have not chosen any, its defaults.

- D-pad right / left: next / previous page. D-pad up: back to page 1.
- Left stick click: interact (with LT: nearest enemy; LB: bags; LB + LT: character).
- Right stick click: game menu (with LT: map; LB: raid cursor; LB + LT: auto-run).

A stick click you have bound yourself keeps your binding.

`/gui bars dynamic` shows another bar while you hold a button. The four diamonds next to the bar light up with the buttons you hold.

| Bar | Keyboard and mouse | Controller |
|---|---|---|
| 2 | Shift | LT |
| 3 | Ctrl | LB |
| 4 | Mouse button 4 | RT |
| 5 | Mouse button 5 | RB |
| 6 | Shift + Ctrl | LT + LB |
| 7 | Shift + mouse button 4 | LT + RT |
| 8 | Shift + mouse button 5 | LT + RB |
| 9 | Ctrl + mouse button 4 | LB + RT |
| 10 | Ctrl + mouse button 5 | LB + RB |
| 11 | Mouse buttons 4 + 5 | RT + RB |

Classes that use extra bars for their forms or stances have fewer free bars: the last pairs then show the bar of the mouse button (or trigger).

Each layout brings its own action bar, one row of 8 or three bars in the two Blizzard layouts, and remembers the one you choose. Controller is kept in all of them.

In Stacked, each bar is on its own. In Edit Mode, open *Pieces* and click the eye of a bar to add it or take it away; click a bar to change its buttons, rows, space, direction and size, and drag it where you want it. The pet and stance bars work the same way.

The first bar has the same spells in every style. Bars 2 and 3 do not: Stacked shows the game's own bars 2 and 3, and the others show pages 2 and 3 of your main bar. To see the same three bars everywhere, turn on *Same three bars* in `/gui`, Action bars. Your spells on those pages are kept: turn it off and they are back.

To see only the buttons you use, turn on *Hide empty buttons* there too. The empty ones come back while you drag a spell.

In the `plates` layout, the Paged, Dynamic and Controller bars are a honeycomb of 8 hexagons. Turn it off in Options, Action Bars, Honeycomb.

If your mouse has no side buttons, use Alt for bar 4 instead (Options, Action Bars). A slot with no usable key gets its own number when that number is free. ConsolePort is optional for this bar. With a controller, the D-pad, X, Y, B and the right stick click cast the 8 buttons and A jumps; without ConsolePort, a button you have bound to something else in the game keeps its binding.

You can keep every ConsolePort module enabled. The GonkastUI bar stays and ConsolePort's own bar is hidden; to use ConsolePort's bar instead, turn off the Action bars module in Options.

## Edit Mode

Type `/gui edit`, or press *Edit Mode* in the options.

- **Move:** drag a piece. It snaps to the others; hold Shift to move it freely. The arrow keys move it 1 pixel, with Shift 10. Right-click puts it back.
- **Its card:** click a piece for its position, size, opacity and when it is seen: always, in combat, with a target, with the mouse, or never. A piece that moves with another, like your cast bar, can be let go there.
- **Several at once:** Ctrl+click them, or draw a box around them. They move together, and you can line them up, space them out or hide them.
- **Pieces:** the whole list. The eye hides a piece or brings it back; click a name to go to it.
- **Undo and Redo:** step by step, also with Ctrl+Z and Ctrl+Y.
- **Just look:** hold Alt, or press the button, to see the screen without the boxes.
- **Your own layouts:** open the layout list and press *Save a copy*, up to four. *Share* gives you a text for a friend, who opens it with *Paste*. Another layout takes its place after a reload.

Edit Mode closes when a fight starts. Your changes are already saved.

## Cooldowns and totems

- **Cooldown wings**: your important spells at both sides of your character, each in a ring that fills again. They take the list from the game's own Cooldown Manager, which has to be on. Choose the abilities and when they show in `/gui`, Combat, Cooldowns.
- **Totem bar**, for shamans: the totems you have out, with the time each one has left. In WoW Forever it has earth, fire, water and air: click to plant one, right-click to dismiss it, and point at it to choose another. Turn it off in `/gui`, Action bars.

## Damage meter and raids

- **Damage meter**: your place, your damage per second and your total in one bar, with the game's own numbers. Point at it and the whole list opens. Click it for damage, healing, damage taken or interrupts; right-click for this fight or all of them, Shift+click to start from zero. It only shows if you have the game's own damage meter turned on; switch ours off to see the game's.
- **Healers' mana**: a thin mana bar in the healers' raid frames. It has its own switch under *Unit frames > Group*.

## Your health and mana text

The numbers on your bars and your pet's stay hidden until you fight. Point at your health bar to see your health, or at your mana bar to see your mana. To keep them always in view, turn off *Hide your health and mana text* in `/gui`, Frames, You & your target.

## Your party's buffs and debuffs

Your heals and buffs on each party member, and what harms them, show beside their frame with the time left in the middle of the icon. You see them when you point at someone or target them; the debuffs you can dispel always show, with the color of their type. To see the rest in combat or always, use *On your party* in `/gui`, Frames, Buffs & debuffs.

## Hunter pets (WoW Forever)

The face on your pet's frame shows its mood. Point at it to see its damage, loyalty and diet.

## Nameplates

- Your debuffs sit over the enemy's name, its buffs on the left, and crowd control bigger on the right, with the time left in the middle of each icon. They show on every enemy.
- With the *Nameplates* layout, your target shows all its buffs and debuffs, yours first, also when it is an ally or its nameplate is out of view. The time left goes under each icon.
- In a group, the bar of an enemy tells you who it is after: green, not you; lime, you are about to pull it; yellow with a yellow edge, you. For a tank, green is yours, lime is slipping away and yellow is lost. *Threat warning* changes it to the edge only, or turns it off. In the Nameplates layout, your target's frame does the same.
- Enemy casts show under the health bar with their icon, name and time: gold can be interrupted, gray with a shield cannot. *Enemy cast bars* changes it to a thin line or turns it off.
- Make the whole nameplate smaller or bigger, from 70% to 150%, and choose the space between nameplates.
- Resize the buff and debuff icons on their own, from 70% to 160% (in the Nameplates layout, also the ones by your frame and your target's), and our damage numbers, from 70% to 200%.
- With a controller, the enemy you are aiming at stands out before you target it: a bigger nameplate with a gold arrow and a light edge. Allies get the arrow over their name.
- Friendly NPCs show their name and what they do (innkeeper, trainer...) when you target them or are about to talk to them. To see the game's own names over all of them, turn off *Friendly NPCs* in `/gui`, Nameplates, Allies. Turning their nameplates off in the game counts too: they stay off.
- GonkastUI turns on the game's nameplate stacking once, so they overlap less. You can turn it off.

All of it is in `/gui`, Nameplates. The buffs and debuffs next to your frame and your target's have their own switches in `/gui`, Frames, Buffs & debuffs.

## Bags, bank, merchants and mail

- **Bags**: all together, with your favorites in their own row and the free slots at the end; by type, in groups you fold with a click on their title and drag to another place (right-click a title to move it or put them all back); as a list, with levels and prices; or with a column of categories, a quality filter and your free slots below. Items that bind when equipped say so (BoE, or WuE for warbound until equipped), and in Retail a small seal marks an appearance you have not collected. The currencies you track are below your gold.
- **Bank**: opens next to your bags with the same look. Right-click moves an item to the other side, Deposit matching stores what already has a stack there (never your favorites) and the + buys the next slot. The Warband tab shows only where the game has it. In Retail, right-click a bank tab to change its name, its icon and what it stores, with a Deposit all button.
- **Merchants**: everything for sale in two columns, with a search. Click to buy, Shift-click to buy several; expensive items and special currencies ask first. You can also drag an item to your bags. Show filters by class or specialization. The round button repairs everything; right-click it to repair a single item, or Shift-click to pay with guild funds. What you sell shows beside it and one click gets it back. When you open a merchant, your gear is repaired with your own gold and your gray items are sold, never your favorites; the chat tells you how much. Both can be turned off in Options, Windows, Bags.
- **Mail**: your letters on the left, the one you are reading on the right. Click a small item to take it without opening the letter, right-click a letter to take everything in it. The medallion takes all mail, except letters you have to pay for. In Send, right-click items in your bags to attach them; your characters, friends and recent names are one click away. Steps aside if Postal or TradeSkillMaster is on.
- **Character**: your gear in a circle around your character. Turn the mouse wheel over the character to zoom in on the face, drag to rotate. The ring behind fills with your experience, in your class color. Click a piece and what else fits there fans out beside it, the best first: hover one to see what you gain and lose, click it to put it on, right-click it to try it on. Right-click on the piece itself still uses it. In the classic style, Details opens the sheet with its stats. You can also drag an item from your bags: the slots where it fits light up, and dropping it on your character puts it in the right one. Show all lists every attribute. Point at an attribute and the pieces that give it light up. A green arrow marks a slot with something better in your bags, a small bar shows wear, a purple rune means it is enchanted and small gems show what is in its sockets, in their color; in red and empty, what is missing (enchants only at max level). In Retail the piece also says its upgrade track. Titles & sets changes your equipment set or title (so does a click on your name) and opens the game's own panel. Needs Bags. There are three more looks: Classic, a narrow window with your gear in two columns and a sheet that slides out at the side; Honeycomb, a framed hall with your attributes on the left and the chosen piece on the right, and Hexagon ring, with your gear in hexagons around you and a tall card. Choose one in `/gui`, Character.

Each one can be turned off in `/gui`, Windows. They need the Bags module.

## Loot

- **Row**: what the enemy drops, in a row above your action bar. Click an item to take it, or Take all; Escape closes it. The rest of the interface hides while you loot, except in combat: there, everything is taken at once and the row shows what you got for a moment, then closes by itself; it stays only if something is left (it can be turned off).
- **Notices**: what you pick up shows on the right and fades away.

Group loot rolls show left of the center as cards with the time left and Need, Greed or Transmog, and Pass; drag Loot rolls in `/gui edit` to move them. With the Need addon on, Need draws them; if you choose our cards, they show Need's results: how many picked what, who won, and everyone's rolls when you point at the item. Choose between the cards, Need and the game's own windows in `/gui`, Windows, Notices & rolls. What you win shows once, with the loot notices. Achievements and the game's other alerts show right of the center and move with Achievements and alerts.

The row and the notices can be turned off, and have their own size, in `/gui`, Windows. With the game's Auto loot on, the row only shows what did not fit in your bags. `/gui test loot` shows both with made-up items.

If you use Plumber and its Loot Window is on, GonkastUI leaves the loot to it. Choose one or the other in `/gui`, Windows, Loot.

## Dialogue

- **NPCs**: when a character talks to you in the game's portrait window, you see only the words, soft and centered, with the voice as always.
- **Birdy**: with the Birdy addon, what the bird says uses the same style instead of its bubble. Everything else is still Birdy's: click the text to close it, right-click for its menu. It goes away at once when combat starts. The bird itself hides and comes back with your frame: if your frame stays in Explorer Mode, so does Birdy; what it says still shows. When Birdy has a story about the zone or someone in it, his speech icon appears next to him: click it (or Birdy) to hear it. Besides Birdy's own zone stories there are new ones about characters and raids. The options set how often, or never.

- **Spoken** (Forever): its recorded voices use the same text beside your character. The first time each character logs in, it becomes Spoken's narrator style; if you had picked another one, yours stays. Click the text to pause, or point at it for previous, next and close. Inside DialogueUI, Spoken's buttons follow your skin.

The words light up one after another as they are read. Turn it off on the same page.

To place them, use Show & move in `/gui`, World, Dialogue (or `/gui test dialogue`) and drag each text; right-click puts it back. `/gui edit` moves them too. The size, and which window to use (GonkastUI, Plumber's Talking Head or the game's own), are on the same page. Birdy has its own settings under *Voices*.

## Conversations and books

While you talk to an NPC, the camera moves in, tilts towards them and frames the scene in the free side of the screen, then returns to where it was. It works with DialogueUI and with the game's own windows. If the window is on the right, the minimap corner hides until you close it. Books and signs get a softer zoom, and the HUD fades while you read, except in combat.

Turn the mouse wheel at any time and the zoom is yours until the next conversation. It steps aside while mounted, in first person, and when DialogueUI's own Camera Movement is on. Turn it off in `/gui`, Travel, Camera.

## Quest tracker

When the game shows its exit button for an event, such as *Leave Catch Up*, it becomes a small X next to the quest title. Failed quests show in red.

Quests of the zone you are in come first, even the ones you do not track, and the nearest becomes your main quest. A quest you focus yourself stays on top until you have been to its zone and left, and one you untrack does not come back by itself. To see only the quests you track, turn off *Quests of your zone first* in `/gui`, World, Quests.

The list shows two quests under your main one, and the mouse wheel moves through the rest. For a longer list, raise *Quests in the list* in `/gui`, World, Quests: up to twelve, as many as fit above your chat.

In a party, a dot for each friend who has the quest shows beside it, in the color of their class; your main quest also says what they have left. Point at a quest to see it all, and Alt+click it to share it. Turn the dots off with *Your group's progress*, on the same page.

## Minimap

The time is under the zone name. Click it to change between your own time and the realm's; hover it to see both. Turn it off in `/gui`, World, Minimap.

In Retail, on your own plot, the HUD steps aside and the house buttons go around the minimap, with the name and level of your house. It all comes back when you leave or when combat starts. Turn *House layout* off in `/gui`, World, Minimap.

## Elite and rare targets

A gold or blue skull beside the name of your target tells you it is elite or rare.

## Minimap badge

Hover the level badge under the minimap and turn the mouse wheel: it goes through your level, tracking, the calendar and your addon buttons. Click to open the one you see. It goes back to your level when you move the mouse away.

While you look for a group, an eye next to the minimap looks around. Click it for the queue options.

## World map

The map fills the window under a thin strip with the path, the zone name in the center and the buttons. Your quests open beside the map, so they don't cover it. If there is no room, or the map is maximized, they open inside, on the right.

- Click a quest to read it and see its zone. The diamond tracks it, and right-click has focus, share and abandon.
- Drag the bottom right corner to resize the window. Double-click it for the usual size.
- **Hide quests / Show quests** closes and opens the quests. The window keeps its size.
- The coordinates of your character and the cursor are at the bottom left.
- If you use Titanview, its drag bar and lock keep working. Its coordinates and its resize corner give way to these.

With the game's controller interface in WoW Forever, the map and the quest list follow the controller, with the same buttons as the game's own map.

Turn it off in `/gui`, Windows, to get the game's own map window back.

## Map addons (Forever)

- **Skycoat**: its snow and rain settle on the GonkastUI minimap ring, with the frost inside it, over the map. In every layout, snow and icicles also settle on your frame and your target's, and snow on the top row of buttons, the controller bar and the quest bar. Turn each one off in Skycoat's own options.
- **OpenMap Minimap**: its map sits inside the GonkastUI ring, without its own frame and buttons. Click the level badge to open the button drawer: OpenMap Minimap opens its settings there, and right-click opens its map tools. If you drag the map away, an arrow on the ring brings you back. Turn OpenMap Minimap off and the normal minimap returns.
- **Titanview**: its button goes in the same drawer.

## Bartender4 and Masque

- **Bartender4**: with it on, its bars take the place of the GonkastUI ones. They fade with Explorer Mode and in dialogs like the rest, and keep the opacity you gave them. Its own menu and bag bars repeat the GonkastUI buttons: turn off either one, Bartender's in `/bt`.
- **Masque**: type `/msq` and choose the *GonkastUI* skin. Bartender's buttons, and those of any other addon that uses Masque, wear the frames of the theme you picked in `/gui`. After changing the theme, reload.

## Improved Forever: Fishing and Camp (Forever)

- **Fishing**: while you fish, the GonkastUI interface goes away and the minimap stays. Your catches hang clear of the minimap in every layout. Our chat stays in place of the fishing one. The camera eases to the Nameplates framing and back, and never changes your distance. A fight brings everything back at once.
- **Camp**: in the campfire and logout scenes everything goes away, minimap and chat included, and comes back when you get up. It starts only once you sit, and shows the time left for the camp benefits. The black bars are thinner and the camera stays yours, with no cuts. Two buttons at the top right stand you up or exit the game.
- **Sit and fish buttons**: near a campfire, a button beside your character sits you down and starts the camp scene. Near water, with a fishing pole in your bags, another one equips it and starts fishing. It knows water by the name of the place and by where you have already swum or fished. Never in combat. Turn them off in `/gui`, World > Minimap.

## Questie (Forever)

With Questie on, the GonkastUI tracker shows every quest Questie tracks, with its level and the distance to the nearest objective. Questie's own tracker is hidden.

- Click a quest to see it on the map, with Questie's icons.
- Right-click opens Questie's menu: focus, show on map, share, link, untrack, abandon and more.
- With TomTom, Ctrl-click points its arrow there.
- With Waypoint UI or Pathlab, Ctrl-click sets the destination there, and again removes it. On Forever this needs Questie, which also adds *Set waypoint* to the map's quest menu.

In `/gui`, World, Quests, you can turn this off or put the nearest quests first. The same page has a *Background* slider: a soft shade behind your quests, with or without Questie.

## Action Combat Mode

Works with Action Combat Mode (the `CombatMode` addon) with nothing to set up:

- It drives the shoulder camera, the dynamic pitch and the target focus; GonkastUI leaves them alone.
- The cursor is released while the bags, the options or Edit Mode are open (they are added to its "Extra Windows").
- In the `plates` layout, Alt + right-click stays with Action Combat Mode; the menus still open by right-clicking the frames with the cursor free, out of combat.

`/gui off ActionCombat` turns this off.

## Report a problem

1. If you can, make it happen again, then type `/gui report` (also in `/gui`, Profiles, Help).
2. Write what happened on the first line, press Select all and then Ctrl+C.
3. Paste it in a [new issue](https://github.com/Gonkast/GonkastUI/issues). A screenshot helps.

The text has the GonkastUI and game versions, your layout, class and level, the addons you have on, how much time and memory GonkastUI uses and its last errors. Your character and realm names are left out, and nothing is sent on its own.

If the game feels slow, open the report right when it happens: the *now* numbers are from the last moments before you opened it.

To go back to the game's own interface, disable GonkastUI in the AddOns list. To turn off a single part, open `/gui`: every part has its switch in its own tab. `/gui off <module>` and `/reload` does the same.
