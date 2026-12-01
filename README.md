# NotPlater - CoA Edition

NotPlater - CoA Edition is an unofficial adaptation of [NotPlater](https://github.com/RichSteini/NotPlater), tailored to Conquest of Azeroth and its custom classes and specializations. It customizes the server's native Ascension nameplates with flexible combat information, detailed visual controls and performance-conscious updates.

## In-game preview

<p align="center">
  <img width="356" height="364" alt="Target highlighting, stacked nameplates, aura timers and health text on training dummies" src="https://github.com/user-attachments/assets/9f753232-4ff3-40ce-8e1c-6397b8fc6e6c" />
</p>

*Combat-oriented layout with multiple nameplates, visible debuffs and a highlighted selected target.*

### Customizable nameplate styles

NotPlater lets you build your own layout: change bar colors, textures, dimensions, text placement, icons and range indicators independently. The following in-game examples illustrate different configurations, not a fixed set of built-in templates.

<table>
  <tr>
    <td align="center" width="50%"><img width="450" height="300" alt="Rounded red and purple NPC health bars with compact names" src="https://github.com/user-attachments/assets/6b319afa-c07e-4b5b-9538-eb973f1d720f" />
<br><sub>Rounded bars, individual NPC colors and compact names</sub></td>
    <td align="center" width="50%"><img width="450" height="300" alt="Purple health bars with names above and range indicators on the right" src="https://github.com/user-attachments/assets/801b38c0-c380-4383-8b9c-af637eb1a6b8" />
<br><sub>Names above health bars, icons and range indicators</sub></td>
  </tr>
  <tr>
    <td align="center" width="50%"><img width="450" height="300" alt="Purple health bars with health percentages and names below" src="https://github.com/user-attachments/assets/279827c6-3119-41fe-a654-e493307dddff" />
<br><sub>Names below bars, health values and percentages</sub></td>
    <td align="center" width="50%"><img width="450" height="300" alt="Compact red enemy bars with shortened names and health values" src="https://github.com/user-attachments/assets/d8a0bedd-e38c-4499-91bf-118911ebc49e" />
<br><sub>Compact enemy bars with shortened names</sub></td>
  </tr>
</table>

## Installation

1. Download `NotPlater-CoA-v1.0.0.zip` from [Releases](../../releases/latest). Use the installation asset, not the automatically generated source-code archive.
2. Close WoW. If updating, back up your existing `Interface/AddOns/NotPlater` folder and `WTF/Account/<ACCOUNT>/SavedVariables/NotPlater.lua`.
3. Remove the old addon folder and extract the new `NotPlater` folder into `Interface/AddOns/`. The resulting path must be `Interface/AddOns/NotPlater/NotPlater.toc`.
4. Enable both NotPlater and the server-provided `Ascension_NamePlates`. Avoid running competing nameplate replacements.
5. Enter `/np` or `/notplater` in game to open the settings.

Existing profiles are stored in `NotPlaterDB`; do not delete SavedVariables when updating. If downloading repository source instead of a release asset, copy only the nested `NotPlater` folder into AddOns.

## Features

| Section | What you can configure |
| --- | --- |
| Threat | Tank and healer/DPS colors, automatic or manual role selection, threat percentage, bar and numerical indicators. |
| Health Bar | Textures, dimensions, colors, class colors, absorb overlay, health text, boss and NPC color rules. |
| Cast Bar | Spell icon, name, timer, textures, colors, interruptibility and important spell rules. |
| Execute | Multiple colored health thresholds, specialization-specific overrides and configurable border highlighting. |
| Name Text / Level Text | Fonts, sizes, colors, positioning and visibility. |
| Icons | Raid markers and supported unit/NPC indicators. |
| Target | Target highlight, borders, scale and non-target transparency. |
| Range Indicator | Range-dependent visual indicators and text, where supported by the client. |
| Buffs / Debuffs | Independent icon layouts, timers, stacks, swipe, sorting, filters and custom spell rules. |
| Smart Auras | Classify crowd control, defensive and offensive spells; customize own/other debuff sizes, separate important auras and hide selected low-priority auras. |
| Filters | Match units and apply visibility or appearance overrides. |
| Smart Nameplates | Simplify ordinary NPCs while preserving detailed information on priority units. |
| Stacking | Native nameplate layout controls, subject to the server's capabilities. |
| Simulator | Animated preview with sample health, spells and auras to test appearance and rules. |
| Templates | Eight animated presets, full template activation or partial application of a settings section. |
| Profiles / Rule Exchange | Save, copy, import and export profiles or share individual rule lists. |
| Diagnostics / Rule Inspector | Investigate performance and rule behavior. |

## Getting started

Open the settings with `/np` or `/notplater`. Use the search field to find a setting by name or category. Start with a template or customize your current profile directly. The following guides cover both the core NotPlater features and the CoA-specific additions.

<img width="1250" height="940" alt="settings" src="https://github.com/user-attachments/assets/dc06500b-803b-4ad7-8358-ba8ed7e4a1f1" />

*Configuration window — grouped navigation, settings search, visual controls and section-level reset.*

### 1. Customize health bars and highlight important NPCs

- **Health Bar → Status Bar:** configure bar textures, dimensions, borders, background, rounded corners, absorb shield overlay and player class colors. Set separate colors for hostile and neutral NPCs, including neutral NPC ID overrides for instances.
- **Health Bar → Health Text:** customize health display, font, size, color and position.
- **Health Bar → Priority NPC Colors:** assign a fixed health-bar color to a particular NPC by ID or name. Use **+ Add NPC** to create a rule or select an NPC in game and click **Add current target**. Set its color and optionally enter a shorter display name in **Rename To**. For example, use purple for dangerous casters and orange for priority kill targets.
- **Health Bar → NPC Rules:** create contextual highlights for NPCs. Choose a condition (Always, In Combat, Casting, Boss, Elite or Low HP), a color and effects such as Glow, Border or Icon. Fixed priority NPC colors take precedence over contextual health-bar colors.
- **Health Bar → Status Bar:** enable **Automatic Boss Coloring**, select **Boss HP Color**, and optionally treat skull-level elites as bosses.
- **Icons → Boss Icon:** customize the boss indicator and use **Additional Boss Icons → Add Boss** to register NPCs by ID or name that require explicit boss recognition.

Use NPC IDs where possible to distinguish creatures with identical names. Player class coloring, when enabled, takes precedence for players; priority NPC colors take precedence over automatic boss and threat colors for NPCs. This makes fixed colors useful for identification, but consider the trade-off if you rely on threat colors as a tank.

### 2. Highlight dangerous casts and customize spell bars

- **Cast Bar → Status Bar:** configure the normal cast bar's texture, size, background, border and color.
- **Spell Icon**, **Spell Time Text** and **Spell Name Text:** control the icon, countdown format, fonts, colors, sizes and placement independently.
- **Cast Bar → Cast Rules → Important Casts:** click **Add Cast**, enter a Spell ID or exact spell name, enable the row, choose a color and set **Cast Scale**. A multiplier of `1.5` makes the important cast larger than the normal bar. You can also rename the displayed spell and restrict the rule to a particular NPC name. Move higher-priority entries above others.
- **Cast Bar → Cast Rules → Interrupt Rules:** register spells that cannot be interrupted and select their common color. Enable automatic detection when supported by the client; manual entries cover spells whose interruptibility is not reported reliably.

For example, make a dangerous heal large and red, a crowd-control cast orange, and uninterruptible casts gray. Test the spell in **Simulator** before entering a dungeon. Interrupt Rules describe interruptibility, not the cooldown of your own interrupt ability.

### 3. Configure threat for your role

Open **Threat → General** and choose Automatic, Tank or Healer/DPS mode. Automatic uses the specialization information available from the client; use manual selection if a custom specialization is not recognized correctly.

Configure the tank and healer/DPS palettes under **Nameplate Colors** to distinguish threat states. The Threat section also provides percentage bars/text, differential text and numerical threat indicators. Enable only the indicators you need. Numerical information depends on the threat data exposed by the server; differential threat can require additional group threat queries.

### 4. Track buffs and debuffs independently

Open **Buffs** or **Debuffs** to enable each container separately and configure its layout, icon size, spacing, positioning, timer text, stack counter, swipe animation and aura border. You can hide stack counters on one container without hiding them on the other.

- **Tracking Settings:** configure automatic aura tracking, ownership and NPC aura options, blacklists and extra tracked auras. Buff tracking also provides options for dispellable, magic and enrage effects, crowd control and short dispellable buffs on players.
- **Tracking (Aura Rules):** use **Add Aura** to enter a Spell ID or spell name, customize its displayed name and color, and optionally restrict it to an NPC. Disable a rule without deleting it or move it in the priority order.
- Select an enemy or friendly unit, click **Read target auras**, then **Add observed** to register a currently observed aura without manually looking up its ID.
- Use **Copy layout from other** to copy the supported layout settings between the buff and debuff containers.

For example, track the DoTs you maintain on enemies, hide distracting auras through the blacklist, and add important defensive effects to your tracked buff list. Duration and swipe information require valid timing data from the client.

### 5. Use Smart Auras for important spell categories

Enable **Smart Auras → General** and configure the relative size of your own and other players' debuffs. Add spell IDs or names in the **Crowd Control**, **Defensive** and **Offensive** tables. Enable separate important aura rows if desired. Non-important permanent auras and non-important foreign auras under heavy nameplate load can be hidden. Existing custom rules and blacklists still apply.

### 6. Configure Execute thresholds for each specialization

In **Execute → General**, enable Dynamic Execute, set a default threshold, and customize marker visibility, width and color. Enable border highlighting and choose its color and width to identify enemies below the highest active threshold.

Use **Additional Markers** for up to seven extra individually colored thresholds (eight total including the default). Under **Spec Overrides**, use **Add current spec** to register the active specialization and add its preferred thresholds. Matching specialization rows replace the default marker set. For example, a specialization with execute mechanics at 20% and 35% can display both marks simultaneously. The highlight is health-based, not an ability readiness indicator.

### 7. Create unit-specific filters

Open **Filters → Filter List** to add a filter or select a preset, then configure it in **Filter Editor**. Enable the filter and choose its criteria: faction, class, NPC service type, instance type, group membership, level, health percentage, unit name, zone, subzone or default health-bar reaction color. All enabled criteria must match.

Under **Effects**, configure which components should be hidden or apply alternative name text formatting. For example, hide distracting components on friendly service NPCs, simplify friendly units in a raid, or use different name text for a particular group of enemies. Check the filter on matching and non-matching units to ensure it is not too broad.

### 8. Customize text, icons, target emphasis and range

- **Name Text / Level Text:** choose fonts, sizes, colors, outlines, alignment, offsets and visibility.
- **Icons:** customize raid markers, boss and supported NPC service indicators. **Quest Icons** provides separate controls for quest NPCs and quest objectives, with size and positioning options for the native quest icons.
- **Target:** customize borders, overlays, mouseover highlighting, target scaling, non-target transparency and shading. Individual component scaling is limited in native mode.
- **Range Indicator:** customize the status bar, text and distance buckets; range estimates depend on the client and available range checks.
- **Stacking:** adjust supported native nameplate layout options; the actual stacking behavior remains controlled by the server's native system.

### 9. Reduce clutter and tune performance

Enable **Smart Nameplates** to simplify ordinary units while retaining full detail on targets, focus, players, bosses and raid-marked units. Optionally retain detail on elite and rare enemies. Choose whether ordinary units show health numbers, names, range indicators or only important auras. Enabled cast bars remain visible.

Open **Diagnostics** to select Balanced, Adaptive, Raid Performance or Quality mode. Adaptive switches its workload strategy at 24 active nameplates. Enable **Measure update cost** when investigating performance, refresh the report, and use **Select Report** to copy it. The **Support Snapshot** is useful for bug reports. Turn measurement off when you no longer need it.

### 10. Preview, save and share your setup

<p align="center">
  <img width="328" height="195" alt="Native simulator showing a sample boss, aura, health text, target indicator and cast bar" src="https://github.com/user-attachments/assets/57d89d6d-a5c2-4a1c-ae3f-862d70557fcc" />
</p>

*Native Simulator — preview health bars, auras, target indicators and animated casts without entering combat.*

- **Simulator:** preview the appearance with animated casts and auras, sample health, unit name and spell IDs. Use it to test important cast colors, Execute marks and aura styling without finding a particular enemy. Some live-client conditions cannot be simulated exactly.
- **Templates:** preview eight animated layouts. Activate a complete template as a new profile, or select a section and use **Apply section only** to retain the rest of your current setup.
- **Profiles:** manage and copy profiles, import/export configurations and use Compare Import to review imported settings.
- **Rule Exchange:** select Buff rules, Debuff rules, Important casts, Interrupt rules, Priority NPC colors, NPC rules or Boss IDs from the dropdown. Export or replace that list independently of the rest of the profile. Back up your list before replacing it.
- **Rule Inspector:** target a nearby NPC and press Refresh to examine matching rules. This is a matching-rules inspector, not an exact final-color solver.
- **Settings Search**, **Reset section** and **Undo section** help navigate and manage supported sections without resetting the entire profile. Undo section is not a full history of individual edits.

## Performance and compatibility

The addon uses the native Ascension nameplate system, cached visual settings, reused frames, adaptive aura processing and a background processing budget. Optional detail reduction can help limit work on ordinary units. Actual performance depends on the client, enabled settings and encounter.

Designed for Conquest of Azeroth, not standard Wrath, Retail or other servers. The server-provided Ascension_NamePlates is required and is not included. Automatic specialization detection, range, threat and some stacking behavior depend on the client API. Simulator and templates are previews and may differ from live nameplates; individual component scaling is not fully supported in native mode.

## Feedback and support

Report bugs and suggestions in [Issues](../../issues). Include the addon version, class and specialization, steps to reproduce, relevant settings and screenshots or Lua errors. Enable Lua errors with `/console scriptErrors 1` followed by `/reload`. Use `/np role` to diagnose automatic role selection. For performance reports, compare the same encounter with and without NotPlater and include reviewed diagnostics. Remove private information before sharing reports.

## Credits and license

- **Original NotPlater:** [RichSteini](https://github.com/RichSteini/NotPlater)
- **CoA Edition:** [Frankyboya](https://github.com/FrankyBoya) (Frankysun)
