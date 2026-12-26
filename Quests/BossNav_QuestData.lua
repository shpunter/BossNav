-- Quests for each dungeon: who gives them, where, for which faction.
--
-- Built from two sources on 2026-11-17:
--   * the WoW Forever dungeon quest guides on warcrafttavern.com (which quests
--     belong to which dungeon, and the quests that are new in Forever), and
--   * the QuestieDB Forever database (github.com/Questie/QuestieDB): quest
--     giver, turn-in NPC, level, faction and the givers' map coordinates.
-- Coordinates are percent across / percent down the zone map. A row with
-- approx = true has a coordinate guessed from a guide's description; the new
-- Forever quests have coordinates from the guides, unverified in game.
--
-- Row fields:
--   id, name, level (lowest level to take it), faction "A" / "H" / "B" (both)
--   qlevel    the quest's own level (decides when it stops giving experience);
--             from QuestieDB, missing on the new Forever quests
--   classes   class-only quest ("Rogue", "Mage" ...)
--   giver     who starts it; start = "item" or "object" when it is not an NPC,
--             from = what drops the item
--   zone,x,y  where the giver stands; inside = true when it starts in the dungeon
--   turnin    who takes it back when not the giver; tzone,tx,ty or tinside
--   pre       quests to do first, in words, where the chain data has none
--   note      what to do / extra hints
-- Quest chains and prerequisites come from BossNav_QuestChains.lua and are
-- attached below: chain (or chainA / chainH), after, afterAny.
local ADDON, ns = ...
-- from the files loaded before this one
local Norm                   = ns.Norm
local CHAIN_STEPS            = ns.QUEST_CHAIN_STEPS
local CHAINS                 = ns.QUEST_CHAINS
local NEEDS                  = ns.QUEST_NEEDS

local QUESTS = {
    ["Ragefire Chasm"] = {
        { id=5728, name="Hidden Enemies", faction="H", level=9, qlevel=16, giver="Thrall", zone="Orgrimmar", x=31.7, y=37.8 },
        { id=5724, name="Returning the Lost Satchel", faction="H", level=9, qlevel=16, giver="Maur Grimtotem", inside=true, turnin="Rahauro", tzone="Thunder Bluff", tx=70.1, ty=29.5 },
        { id=5722, name="Searching for the Lost Satchel", faction="H", level=9, qlevel=16, giver="Rahauro", zone="Thunder Bluff", x=70.1, y=29.5, turnin="Maur Grimtotem", tinside=true },
        { id=5761, name="Slaying the Beast", faction="H", level=9, qlevel=16, giver="Neeru Fireblade", zone="Orgrimmar", x=49.5, y=50.6 },
        { id=5723, name="Testing an Enemy's Strength", faction="H", level=9, qlevel=15, giver="Rahauro", zone="Thunder Bluff", x=70.1, y=29.5 },
        { id=5725, name="The Power to Destroy...", faction="H", level=9, qlevel=16, giver="Varimathras", zone="Undercity", x=56.2, y=92.2 },
    },
    ["Wailing Caverns"] = {
        { id=914, name="Leaders of the Fang", faction="H", level=11, qlevel=22, giver="Nara Wildmane", zone="Thunder Bluff", x=75.7, y=31.6 },
        { id=962, name="Serpentbloom", faction="H", level=14, qlevel=18, giver="Apothecary Zamah", zone="Thunder Bluff", x=22.8, y=20.9 },
        { id=1486, name="Deviate Hides", faction="B", level=13, qlevel=17, giver="Nalpak", zone="The Barrens", x=46.0, y=35.7 },
        { id=1491, name="Smart Drinks", faction="B", level=13, qlevel=18, giver="Mebok Mizzyrix", zone="The Barrens", x=62.4, y=37.6 },
        { id=959, name="Trouble at the Docks", faction="B", level=14, qlevel=18, giver="Crane Operator Bigglefuzz", zone="The Barrens", x=63.1, y=37.6 },
        { id=1487, name="Deviate Eradication", faction="B", level=15, qlevel=21, giver="Ebru", zone="The Barrens", x=46.0, y=35.7 },
        { id=6981, name="The Glowing Shard", faction="B", level=15, qlevel=26, giver="Glowing Shard", start="item", from="Mutanus the Devourer", inside=true, turnin="Falla Sagewind", tzone="The Barrens", tx=48.2, ty=32.8 },
    },
    ["The Deadmines"] = {
        { id=92753, name="Destruction in Deadmines", faction="A", level=9, giver="Alba Fairmoon", zone="Westfall", x=56.5, y=47.5, approx=true, note="Place the explosives at the forge near Gilnid" },
        { id=168, name="Collecting Memories", faction="A", level=14, qlevel=18, giver="Wilder Thistlenettle", zone="Stormwind City", x=70.3, y=40.8 },
        { id=214, name="Red Silk Bandanas", faction="A", level=14, qlevel=17, giver="Scout Riell", zone="Westfall", x=56.7, y=47.4 },
        { id=166, name="The Defias Brotherhood", faction="A", level=14, qlevel=22, giver="Gryan Stoutmantle", zone="Westfall", x=56.3, y=47.5 },
        { id=167, name="Oh Brother. . .", faction="A", level=15, qlevel=20, giver="Wilder Thistlenettle", zone="Stormwind City", x=70.3, y=40.8 },
        { id=2040, name="Underground Assault", faction="A", level=15, qlevel=20, giver="Shoni the Shilent", zone="Stormwind City", x=62.6, y=34.1 },
        { id=373, name="The Unsent Letter", faction="A", level=16, qlevel=22, giver="An Unsent Letter", start="item", from="Edwin VanCleef", inside=true, turnin="Baros Alexston", tzone="Stormwind City", tx=57.7, ty=47.9 },
    },
    ["Shadowfang Keep"] = {
        { id=1654, name="The Test of Righteousness", faction="A", level=20, qlevel=22, classes="Paladin", giver="Jordan Stilwell", zone="Dun Morogh", x=52.5, y=36.9 },
        { id=1013, name="The Book of Ur", faction="H", level=16, qlevel=26, giver="Keeper Bel'dugur", zone="Undercity", x=53.7, y=54.5 },
        { id=1014, name="Arugal Must Die", faction="H", level=18, qlevel=27, giver="Dalar Dawnweaver", zone="Silverpine Forest", x=44.2, y=39.8 },
        { id=1098, name="Deathstalkers in Shadowfang", faction="H", level=18, qlevel=25, giver="High Executor Hadrec", zone="Silverpine Forest", x=43.4, y=40.9, turnin="Deathstalker Vincent", tinside=true },
        { id=78261, name="The Horn of Xelthos", faction="B", level=20, classes="Rogue", note="Rogue class quest, done solo; giver not known yet" },
        { id=1740, name="The Orb of Soran'ruk", faction="B", level=20, qlevel=25, classes="Warlock", giver="Doan Karhan", zone="The Barrens", x=49.3, y=57.2 },
    },
    ["The Stockade"] = {
        { id=391, name="The Stockade Riots", faction="A", level=16, qlevel=29, giver="Warden Thelwater", zone="Stormwind City", x=51.5, y=69.4 },
        { id=377, name="Crime and Punishment", faction="A", level=22, qlevel=26, giver="Councilman Millstipe", zone="Duskwood", x=71.9, y=47.8 },
        { id=387, name="Quell The Uprising", faction="A", level=22, qlevel=26, giver="Warden Thelwater", zone="Stormwind City", x=51.5, y=69.4 },
        { id=388, name="The Color of Blood", faction="A", level=22, qlevel=26, giver="Nikova Raskol", zone="Stormwind City", x=73.8, y=54.6 },
        { id=378, name="The Fury Runs Deep", faction="A", level=22, qlevel=27, giver="Motley Garmason", zone="Wetlands", x=49.7, y=18.2 },
        { id=386, name="What Comes Around...", faction="A", level=22, qlevel=25, giver="Guard Berton", zone="Redridge Mountains", x=21.2, y=46.6 },
    },
    ["City of Dalaran"] = {
        { id=92456, name="A Green Sample", faction="A", level=28, giver="Shylamiir", zone="Stormwind City", x=31.4, y=63.0, note="Herbalism trainer in The Park. Fel Infused Blossom from the green bulbs in Runeweaver Square" },
        { id=92432, name="An Alarming Request", faction="A", level=28, giver="Emissary Jaques", zone="Hillsbrad Foothills", x=48.3, y=60.1, note="Southshore. Needed before Modera's quests" },
        { id=92458, name="Heart of Disruption", faction="A", level=28, giver="Image of Archmage Modera", zone="Silverpine Forest", x=68.5, y=45.1, note="Arcane Mote from the Shade of the Archmage; afterwards Friend of the Kirin Tor" },
        { id=92489, name="Power Overwhelming", faction="A", level=28, giver="High Sorcerer Andromath", zone="Stormwind City", x=48.9, y=87.7, note="Slay the Arcanic Enigma patrolling north-east Dalaran" },
        { id=92457, name="Starving Arcane", faction="A", level=28, giver="Image of Archmage Modera", zone="Silverpine Forest", x=68.5, y=45.1, note="8 Seeking Remnants, 8 Saturated Remnants, 8 Mana Echoes" },
        { id=92434, name="Blood in the Streets", faction="H", level=28, giver="Magus Wordeen Voidglare", zone="Hillsbrad Foothills", x=61.6, y=20.9, turnin="Image of Archmage Modera", tzone="Silverpine Forest", tx=68.5, ty=45.1, note="Horde attunement, step 3: talk to Modera at the sewer entrance" },
        { id=96984, name="Heart of Disruption", faction="H", level=28, giver="Image of Archmage Modera", zone="Silverpine Forest", x=68.5, y=45.1, turnin="Magus Wordeen Voidglare", tzone="Hillsbrad Foothills", tx=61.5, ty=20.9, note="Arcane Mote from the Shade of the Archmage, the last boss" },
        { id=96987, name="Opportunistic Education", faction="H", level=28, giver="Rexxie Copperclutch", inside=true, note="Right of the entrance. Tome from a bookshelf in the Atrium of Fortune" },
        { id=96988, name="Source of Power", faction="H", level=28, giver="Doctor Martin Felben", zone="Undercity", x=46.4, y=74.3, note="6 Cracked Sentry Cores from Fragmented Sentries in the streets" },
        { id=96986, name="The Grave Knight", faction="H", level=28, giver="Melisara", zone="Hillsbrad Foothills", x=62.6, y=20.6, note="Kill Atrexis the Grave Knight, the first boss" },
        { id=545, name="Dalaran Patrols", faction="H", level=30, qlevel=35, giver="Magus Wordeen Voidglare", zone="Hillsbrad Foothills", x=61.6, y=20.9, note="Horde attunement, step 2" },
        { id=93680, name="Key to the City", faction="H", level=30, giver="Magus Wordeen Voidglare", zone="Hillsbrad Foothills", x=61.6, y=20.9, note="Horde attunement, step 1 (with Prison Break In): Grimy Key from the Warden's Footlocker in the internment camp" },
        { id=544, name="Prison Break In", faction="H", level=30, qlevel=34, giver="Magus Wordeen Voidglare", zone="Hillsbrad Foothills", x=61.6, y=20.9, note="Horde attunement for the City of Dalaran, step 1 (with Key to the City)" },
    },
    ["Blackfathom Deeps"] = {
        { id=971, name="Knowledge in the Deeps", faction="A", level=10, giver="Gerrig Bonegrip", zone="Ironforge", x=50.8, y=5.6 },
        { id=1200, name="Blackfathom Villainy", faction="A", level=18, giver="Argent Guard Thaelrid", inside=true, turnin="Dawnwatcher Selgorm", tzone="Darnassus", tx=56.2, ty=24.4 },
        { id=1198, name="In Search of Thaelrid", faction="A", level=18, giver="Dawnwatcher Shaedlass", zone="Darnassus", x=55.4, y=25.0, turnin="Argent Guard Thaelrid", tinside=true },
        { id=1275, name="Researching the Corruption", faction="A", level=18, giver="Gershala Nightwhisper", zone="Darkshore", x=38.3, y=43.0 },
        { id=1654, name="The Test of Righteousness", faction="A", level=20, qlevel=22, classes="Paladin", giver="Jordan Stilwell", zone="Dun Morogh", x=52.5, y=36.9 },
        { id=1199, name="Twilight Falls", faction="A", level=20, giver="Argent Guard Manados", zone="Darnassus", x=55.2, y=24.0 },
        { id=6564, name="Allegiance to the Old Gods", faction="H", level=17, qlevel=22, giver="Damp Note", start="item", from="Blackfathom Tide Priestess", zone="Darkshore", x=31.4, y=92.3, turnin="Je'neu Sancrea", tzone="Ashenvale", tx=11.6, ty=34.3 },
        { id=6563, name="The Essence of Aku'Mai", faction="H", level=17, qlevel=22, giver="Je'neu Sancrea", zone="Ashenvale", x=11.6, y=34.3 },
        { id=6561, name="Blackfathom Villainy", faction="H", level=18, giver="Argent Guard Thaelrid", inside=true, turnin="Bashana Runetotem", tzone="Thunder Bluff", tx=71.1, ty=34.2 },
        { id=6921, name="Amongst the Ruins", faction="H", level=21, giver="Je'neu Sancrea", zone="Ashenvale", x=11.6, y=34.3, note="Fathom Core under water; the standing stone summons Baron Aquanis" },
        { id=6922, name="Baron Aquanis", faction="H", level=21, giver="Strange Water Globe", start="item", from="Baron Aquanis", inside=true, turnin="Je'neu Sancrea", tzone="Ashenvale", tx=11.6, ty=34.3 },
        { id=1740, name="The Orb of Soran'ruk", faction="B", level=20, qlevel=25, classes="Warlock", giver="Doan Karhan", zone="The Barrens", x=49.3, y=57.2 },
    },
    ["Gnomeregan"] = {
        { id=2926, name="Gnogaine", faction="A", level=20, giver="Ozzie Togglevolt", zone="Dun Morogh", x=45.9, y=49.4 },
        { id=2928, name="Gyrodrillmatic Excavationators", faction="A", level=20, giver="Shoni the Shilent", zone="Stormwind City", x=62.6, y=34.1 },
        { id=2922, name="Save Techbot's Brain!", faction="A", level=20, giver="Tinkmaster Overspark", zone="Ironforge", x=69.5, y=50.3 },
        { id=2962, name="The Only Cure is More Green Glow", faction="A", level=20, giver="Ozzie Togglevolt", zone="Dun Morogh", x=45.9, y=49.4 },
        { id=2924, name="Essential Artificials", faction="A", level=24, giver="Klockmort Spannerspan", zone="Ironforge", x=67.9, y=46.1 },
        { id=2930, name="Data Rescue", faction="A", level=25, giver="Master Mechanic Castpipe", zone="Ironforge", x=69.8, y=48.1 },
        { id=2929, name="The Grand Betrayal", faction="A", level=25, giver="High Tinker Mekkatorque", zone="Ironforge", x=68.8, y=49.0 },
        { id=2843, name="Gnomer-gooooone!", faction="H", level=20, giver="Scooty", zone="Stranglethorn Vale", x=27.6, y=77.5 },
        { id=2842, name="Chief Engineer Scooty", faction="H", level=25, giver="Sovik", zone="Orgrimmar", x=75.5, y=25.4, turnin="Scooty", tzone="Stranglethorn Vale", tx=27.6, ty=77.5 },
        { id=2841, name="Rig Wars", faction="H", level=25, giver="Nogg", zone="Orgrimmar", x=76.0, y=25.4 },
        { id=2904, name="A Fine Mess", faction="B", level=24, giver="Kernobee", inside=true, turnin="Scooty", tzone="Stranglethorn Vale", tx=27.6, ty=77.5 },
        { id=2951, name="The Sparklematic 5200!", faction="B", level=25, giver="The Sparklematic 5200", start="object", inside=true },
        { id=2945, name="Grime-Encrusted Ring", faction="B", level=28, giver="Grime-Encrusted Ring", start="item", from="Dark Iron Agent", inside=true, turnin="The Sparklematic 5200", tinside=true },
    },
    ["Scarlet Monastery"] = {
        { id=1050, name="Mythology of the Titans", faction="A", level=28, qlevel=38, giver="Librarian Mae Paledust", zone="Ironforge", x=75.0, y=12.5 },
        { id=96800, name="Past Due", faction="A", level=30, giver="Magus Olvek", zone="Dalaran", note="Silver Enclave in Dalaran. Library wing: loot the book from Arcanist Doan" },
        { id=1053, name="In the Name of the Light", faction="A", level=34, qlevel=40, giver="Raleigh the Devout", zone="Hillsbrad Foothills", x=51.5, y=58.4 },
        { id=1160, name="Test of Lore", faction="H", level=25, qlevel=36, giver="Parqual Fintallas", zone="Undercity", x=57.8, y=65.4 },
        { id=1051, name="Vorrel's Revenge", faction="H", level=25, qlevel=33, giver="Vorrel Sengutz", inside=true, turnin="Monika Sengutz", tzone="Hillsbrad Foothills", tx=62.7, ty=18.9 },
        { id=1049, name="Compendium of the Fallen", faction="H", level=28, qlevel=38, giver="Sage Truthseeker", zone="Thunder Bluff", x=34.4, y=46.9 },
        { id=1113, name="Hearts of Zeal", faction="H", level=30, qlevel=33, giver="Master Apothecary Faranell", zone="Undercity", x=48.8, y=69.3 },
        { id=1048, name="Into The Scarlet Monastery", faction="H", level=33, qlevel=42, giver="Varimathras", zone="Undercity", x=56.2, y=92.2 },
        { id=1951, name="Rituals of Power", faction="B", level=30, qlevel=40, classes="Mage", giver="Magus Tirth", zone="Thousand Needles", x=78.3, y=75.7, turnin="Tabetha", tzone="Dustwallow Marsh", tx=46.1, ty=57.1 },
    },
    ["Razorfen Kraul"] = {
        { id=1701, name="Fire Hardened Mail", faction="A", level=20, qlevel=28, classes="Warrior", giver="Furen Longbeard", zone="Stormwind City", x=64.6, y=37.2 },
        { id=1142, name="Mortality Wanes", faction="A", level=25, qlevel=30, giver="Heralath Fallowbrook", inside=true, turnin="Treshala Fallowbrook", tzone="Darnassus", tx=69.5, ty=67.8 },
        { id=1101, name="The Crone of the Kraul", faction="A", level=29, qlevel=34, giver="Falfindel Waywarder", zone="Feralas", x=89.6, y=46.6 },
        { id=1838, name="Brutal Armor", faction="H", level=20, qlevel=30, classes="Warrior", giver="Thun'grim Firegaze", zone="The Barrens", x=57.2, y=30.3 },
        { id=6522, name="An Unholy Alliance", faction="H", level=28, qlevel=36, giver="Small Scroll", start="item", from="Charlga Razorflank", inside=true, turnin="Varimathras", tzone="Undercity", tx=56.2, ty=92.2 },
        { id=1102, name="A Vengeful Fate", faction="H", level=29, qlevel=34, giver="Auld Stonespire", zone="Thunder Bluff", x=36.0, y=59.9 },
        { id=1109, name="Going, Going, Guano!", faction="H", level=30, qlevel=33, giver="Master Apothecary Faranell", zone="Undercity", x=48.8, y=69.3 },
        { id=1221, name="Blueleaf Tubers", faction="B", level=20, qlevel=26, giver="Mebok Mizzyrix", zone="The Barrens", x=62.4, y=37.6 },
        { id=1144, name="Willix the Importer", faction="B", level=23, qlevel=30, giver="Willix the Importer", inside=true },
    },
    ["Razorfen Downs"] = {
        { id=3636, name="Bring the Light", faction="A", level=39, qlevel=42, giver="Archbishop Benedictus", zone="Stormwind City", x=50.3, y=45.5 },
        { id=6521, name="An Unholy Alliance", faction="H", level=28, qlevel=36, giver="Varimathras", zone="Undercity", x=56.2, y=92.2 },
        { id=3341, name="Bring the End", faction="H", level=37, qlevel=42, giver="Andrew Brownell", zone="Undercity", x=74.0, y=33.3 },
        { id=6626, name="A Host of Evil", faction="B", level=28, qlevel=35, giver="Myriam Moonsinger", zone="The Barrens", x=49.0, y=94.9 },
        { id=3525, name="Extinguishing the Idol", faction="B", level=32, qlevel=37, giver="Belnistrasz", inside=true },
        { id=3523, name="Scourge of the Downs", faction="B", level=32, qlevel=37, giver="Belnistrasz", inside=true },
    },
    ["Uldaman"] = {
        { id=704, name="Agmond's Fate", faction="A", level=30, qlevel=38, giver="Prospector Ironband", zone="Loch Modan", x=65.9, y=65.6 },
        { id=1360, name="Reclaimed Treasures", faction="A", level=33, qlevel=43, giver="Krom Stoutarm", zone="Ironforge", x=74.2, y=9.4 },
        { id=722, name="Amulet of Secrets", faction="A", level=35, qlevel=40, giver="Hammertoe Grez", zone="Loch Modan", x=37.3, y=85.8 },
        { id=2240, name="The Hidden Chamber", faction="A", level=35, qlevel=40, giver="Baelog", inside=true, at="The Lost Dwarves", turnin="Prospector Stormpike", tzone="Ironforge", tx=74.6, ty=11.7 },
        { id=2398, name="The Lost Dwarves", faction="A", level=35, qlevel=40, giver="Prospector Stormpike", zone="Ironforge", x=74.6, y=11.7, turnin="Baelog", tinside=true, tat="The Lost Dwarves" },
        { id=1139, name="The Lost Tablets of Will", faction="A", level=35, qlevel=45, giver="Advisor Belgrum", zone="Ironforge", x=77.3, y=9.7 },
        { id=17, name="Uldaman Reagent Run", faction="A", level=36, qlevel=42, giver="Ghak Healtouch", zone="Loch Modan", x=37.1, y=49.4 },
        { id=2198, name="The Shattered Necklace", faction="A", level=37, qlevel=41, giver="Shattered Necklace", start="item", from="Shadowforge Surveyor, Shadowforge Ruffian, Shadowforge Digger", zone="Loch Modan", x=37.4, y=89.2, turnin="Talvash del Kissel", tzone="Ironforge", tx=36.4, ty=3.6 },
        { id=2342, name="Reclaimed Treasures", faction="H", level=33, qlevel=43, giver="Patrick Garrett", zone="Undercity", x=62.3, y=48.6 },
        { id=2202, name="Uldaman Reagent Run", faction="H", level=36, qlevel=42, giver="Jarkal Mossmeld", zone="Badlands", x=2.4, y=46.1 },
        { id=2283, name="Necklace Recovery", faction="H", level=37, qlevel=41, giver="Dran Droffers", zone="Orgrimmar", x=59.5, y=36.6 },
        { id=709, name="Solution to Doom", faction="B", level=30, qlevel=40, giver="Theldurin the Lost", zone="Badlands", x=51.4, y=76.9 },
        { id=2278, name="The Platinum Discs", faction="B", level=40, qlevel=47, giver="The Discs of Norgannon", start="object", inside=true },
    },
    ["Zul'Farrak"] = {
        { id=2991, name="Nekrum's Medallion", faction="A", level=40, qlevel=47, giver="Thadius Grimshade", zone="Blasted Lands", x=66.9, y=19.5 },
        { id=2769, name="The Brassbolts Brothers", faction="A", level=40, qlevel=46, giver="Klockmort Spannerspan", zone="Ironforge", x=67.9, y=46.1, turnin="Wizzle Brassbolts", tzone="Thousand Needles", tx=78.1, ty=77.1 },
        { id=2936, name="The Spider God", faction="H", level=40, qlevel=45, giver="Master Gadrin", zone="Durotar", x=56.0, y=74.7 },
        { id=2768, name="Divino-matic Rod", faction="B", level=40, qlevel=47, giver="Chief Engineer Bilgewhizzle", zone="Tanaris", x=52.5, y=28.5 },
        { id=2770, name="Gahz'rilla", faction="B", level=40, qlevel=50, giver="Wizzle Brassbolts", zone="Thousand Needles", x=78.1, y=77.1 },
        { id=2865, name="Scarab Shells", faction="B", level=40, qlevel=45, giver="Tran'rek", zone="Tanaris", x=51.6, y=26.8 },
        { id=3527, name="The Prophecy of Mosh'aru", faction="B", level=40, qlevel=47, giver="Yeh'kinya", zone="Tanaris", x=67.0, y=22.4 },
        { id=2846, name="Tiara of the Deep", faction="B", level=40, qlevel=46, giver="Tabetha", zone="Dustwallow Marsh", x=46.1, y=57.1 },
        { id=3042, name="Troll Temper", faction="B", level=40, qlevel=45, giver="Trenton Lighthammer", zone="Tanaris", x=51.4, y=28.8 },
    },
    ["Maraudon"] = {
        { id=7070, name="Shadowshard Fragments", faction="A", level=38, qlevel=42, giver="Archmage Tervosh", zone="Dustwallow Marsh", x=66.4, y=49.3 },
        { id=7041, name="Vyletongue Corruption", faction="A", level=41, qlevel=47, giver="Talendria", zone="Desolace", x=68.5, y=8.9 },
        { id=7065, name="Corruption of Earth and Seed", faction="A", level=45, qlevel=51, giver="Keeper Marandis", zone="Desolace", x=63.8, y=10.7 },
        { id=7068, name="Shadowshard Fragments", faction="H", level=38, qlevel=42, giver="Uthel'nay", zone="Orgrimmar", x=39.2, y=86.3 },
        { id=7029, name="Vyletongue Corruption", faction="H", level=41, qlevel=47, giver="Vark Battlescar", zone="Desolace", x=23.2, y=70.3 },
        { id=7064, name="Corruption of Earth and Seed", faction="H", level=45, qlevel=51, giver="Selendra", zone="Desolace", x=26.9, y=77.7 },
        { id=7067, name="The Pariah's Instructions", faction="B", level=39, qlevel=48, giver="Centaur Pariah", zone="Desolace", x=50.4, y=86.7 },
        { id=7044, name="Legends of Maraudon", faction="B", level=41, qlevel=49, giver="Cavindra", zone="Desolace", x=32.1, y=64.0, turnin="Celebras the Redeemed", tinside=true, tat="Celebras the Cursed" },
        { id=7046, name="The Scepter of Celebras", faction="B", level=41, qlevel=49, giver="Celebras the Redeemed", inside=true, at="Celebras the Cursed", note="Celebras the Redeemed shows up where you kill Celebras the Cursed" },
        { id=7066, name="Seed of Life", faction="B", level=45, qlevel=51, giver="Zaetar's Spirit", inside=true, at="Princess Theradras", turnin="Keeper Remulos", tzone="Moonglade", tx=36.2, ty=41.8, note="Zaetar's Spirit shows up where you kill Princess Theradras" },
        { id=7028, name="Twisted Evils", faction="B", level=41, qlevel=47, giver="Willow", zone="Desolace", x=62.2, y=39.6 },
    },
    ["The Temple of Atal'Hakkar"] = {
        { id=1475, name="Into The Temple of Atal'Hakkar", faction="A", level=41, qlevel=50, giver="Brohann Caskbelly", zone="Stormwind City", x=69.5, y=40.4 },
        { id=3445, name="The Sunken Temple", faction="A", level=46, qlevel=51, giver="Angelas Moonbreeze", zone="Feralas", x=31.8, y=45.6, turnin="Marvon Rivetseeker", tzone="Tanaris", tx=52.7, ty=45.9 },
        { id=4143, name="Haze of Evil", faction="A", level=47, qlevel=52, giver="Gregan Brewspewer", zone="Feralas", x=45.1, y=25.6, turnin="Muigin", tzone="Un'Goro Crater", tx=42.9, ty=9.6 },
        { id=8418, name="Forging the Mightstone", faction="A", level=50, qlevel=52, classes="Paladin", giver="Commander Ashlam Valorfist", zone="Western Plaguelands", x=42.7, y=84.0 },
        { id=1445, name="The Temple of Atal'Hakkar", faction="H", level=38, qlevel=50, giver="Fel'zerul", zone="Swamp of Sorrows", x=47.9, y=54.8 },
        { id=3380, name="The Sunken Temple", faction="H", level=46, qlevel=51, giver="Witch Doctor Uzer'i", zone="Feralas", x=74.4, y=43.4, turnin="Marvon Rivetseeker", tzone="Tanaris", tx=52.7, ty=45.9 },
        { id=4146, name="Zapper Fuel", faction="H", level=47, qlevel=52, giver="Liv Rizzlefix", zone="The Barrens", x=62.5, y=38.7, turnin="Larion", tzone="Un'Goro Crater", tx=45.5, ty=8.7 },
        { id=8413, name="Da Voodoo", faction="H", level=50, qlevel=52, classes="Shaman", giver="Bath'rah the Windwatcher", zone="Alterac Mountains", x=80.5, y=66.9 },
        { id=1446, name="Jammal'an the Prophet", faction="B", level=38, qlevel=53, giver="Atal'ai Exile", zone="The Hinterlands", x=33.8, y=75.2 },
        { id=3528, name="The God Hakkar", faction="B", level=40, qlevel=53, giver="Yeh'kinya", zone="Tanaris", x=67.0, y=22.4 },
        { id=3446, name="Into the Depths", faction="B", level=46, qlevel=51, giver="Marvon Rivetseeker", zone="Tanaris", x=52.7, y=45.9, turnin="Altar of Hakkar", tinside=true },
        { id=3447, name="Secret of the Circle", faction="B", level=46, qlevel=51, giver="Marvon Rivetseeker", zone="Tanaris", x=52.7, y=45.9, turnin="Idol of Hakkar", tinside=true },
        { id=3444, name="The Stone Circle", faction="B", level=46, qlevel=51, giver="Marvon Rivetseeker", zone="Tanaris", x=52.7, y=45.9 },
        { id=3373, name="The Essence of Eranikus", faction="B", level=48, qlevel=55, giver="Essence of Eranikus", start="item", from="Shade of Eranikus", inside=true, turnin="Essence Font", tinside=true },
        { id=9053, name="A Better Ingredient", faction="B", level=50, qlevel=52, classes="Druid", giver="Torwa Pathfinder", zone="Un'Goro Crater", x=71.6, y=76.0 },
        { id=8257, name="Blood of Morphaz", faction="B", level=50, qlevel=52, classes="Priest", giver="Ogtinc", zone="Azshara", x=42.4, y=42.6, turnin="Greta Mosshoof", tzone="Felwood", tx=51.2, ty=82.1 },
        { id=8253, name="Destroy Morphaz", faction="B", level=50, qlevel=52, classes="Mage", giver="Archmage Xylem", zone="Azshara", x=29.2, y=40.2 },
        { id=8236, name="The Azure Key", faction="B", level=50, qlevel=52, classes="Rogue", giver="Archmage Xylem", zone="Azshara", x=29.2, y=40.2, turnin="Lord Jorach Ravenholdt", tzone="Alterac Mountains", tx=86.0, ty=78.9 },
        { id=8232, name="The Green Drake", faction="B", level=50, qlevel=52, classes="Hunter", giver="Ogtinc", zone="Azshara", x=42.4, y=42.6 },
        { id=8422, name="Trolls of a Feather", faction="B", level=50, qlevel=52, classes="Warlock", giver="Impsy", zone="Felwood", x=41.4, y=45.0 },
        { id=8425, name="Voodoo Feathers", faction="B", level=50, qlevel=52, classes="Warrior", giver="Fallen Hero of the Horde", zone="Swamp of Sorrows", x=34.3, y=66.1 },
    },
    ["Blackrock Depths"] = {
        { id=4263, name="Incendius!", faction="A", level=48, qlevel=56, giver="Jalinda Sprig", zone="Burning Steppes", x=85.4, y=70.1 },
        { id=4262, name="Overmaster Pyron", faction="A", level=48, qlevel=52, giver="Jalinda Sprig", zone="Burning Steppes", x=85.4, y=70.1 },
        { id=4126, name="Hurley Blackbreath", faction="A", level=50, qlevel=55, giver="Ragnar Thunderbrew", zone="Dun Morogh", x=46.8, y=52.4 },
        { id=4341, name="Kharan Mighthammer", faction="A", level=50, qlevel=59, giver="King Magni Bronzebeard", zone="Ironforge", x=39.1, y=56.2, turnin="Kharan Mighthammer", tinside=true, tat="High Interrogator Gerstahn" },
        { id=4342, name="Kharan's Tale", faction="A", level=50, qlevel=59, giver="Kharan Mighthammer", inside=true, at="High Interrogator Gerstahn" },
        { id=4361, name="The Bearer of Bad News", faction="A", level=50, qlevel=59, giver="Kharan Mighthammer", inside=true, at="High Interrogator Gerstahn", turnin="King Magni Bronzebeard", tzone="Ironforge", tx=39.1, ty=56.2 },
        { id=4362, name="The Fate of the Kingdom", faction="A", level=50, qlevel=59, giver="King Magni Bronzebeard", zone="Ironforge", x=39.1, y=56.2, turnin="Princess Moira Bronzebeard", tinside=true, tat="Emperor Dagran Thaurissan" },
        { id=4286, name="The Good Stuff", faction="A", level=50, qlevel=56, giver="Oralius", zone="Burning Steppes", x=84.6, y=68.7 },
        { id=4363, name="The Princess's Surprise", faction="A", level=50, qlevel=59, giver="Princess Moira Bronzebeard", inside=true, at="Emperor Dagran Thaurissan", turnin="King Magni Bronzebeard", tzone="Ironforge", tx=39.1, ty=56.2 },
        { id=3981, name="Commander Gor'shak", faction="H", level=48, qlevel=52, giver="Galamav the Marksman", zone="Badlands", x=6.0, y=47.7, turnin="Commander Gor'shak", tinside=true, tat="High Interrogator Gerstahn" },
        { id=3907, name="Disharmony of Fire", faction="H", level=48, qlevel=56, giver="Thunderheart", zone="Badlands", x=3.3, y=48.3 },
        { id=3906, name="Disharmony of Flame", faction="H", level=48, qlevel=52, giver="Thunderheart", zone="Badlands", x=3.3, y=48.3 },
        { id=4081, name="KILL ON SIGHT: Dark Iron Dwarves", faction="H", level=48, qlevel=52, giver="WANTED", start="object", zone="Badlands", x=3.7, y=47.4, turnin="Warlord Goretooth", tzone="Badlands", tx=5.8, ty=47.5 },
        { id=4002, name="The Eastern Kingdom", faction="H", level=48, qlevel=54, giver="Thrall", zone="Orgrimmar", x=31.7, y=37.8 },
        { id=7201, name="The Last Element", faction="H", level=48, qlevel=54, giver="Shadowmage Vivian Lagrave", zone="Badlands", x=2.9, y=47.8 },
        { id=4004, name="The Princess Saved?", faction="H", level=48, qlevel=60, giver="Princess Moira Bronzebeard", inside=true, at="Emperor Dagran Thaurissan", turnin="Thrall", tzone="Orgrimmar", tx=31.7, ty=37.8 },
        { id=4003, name="The Royal Rescue", faction="H", level=48, qlevel=59, giver="Thrall", zone="Orgrimmar", x=31.7, y=37.8, turnin="Princess Moira Bronzebeard", tinside=true, tat="Emperor Dagran Thaurissan" },
        { id=3982, name="What Is Going On?", faction="H", level=48, qlevel=54, giver="Commander Gor'shak", inside=true, at="High Interrogator Gerstahn" },
        { id=4001, name="What Is Going On?", faction="H", level=48, qlevel=54, giver="Commander Gor'shak", inside=true, at="High Interrogator Gerstahn", turnin="Thrall", tzone="Orgrimmar", tx=31.7, ty=37.8 },
        { id=4082, name="KILL ON SIGHT: High Ranking Dark Iron Officials", faction="H", level=50, qlevel=54, giver="KILL ON SIGHT", start="object", zone="Badlands", x=3.9, y=46.7, turnin="Warlord Goretooth", tzone="Badlands", tx=5.8, ty=47.5 },
        { id=4134, name="Lost Thunderbrew Recipe", faction="H", level=50, qlevel=55, giver="Shadowmage Vivian Lagrave", zone="Badlands", x=2.9, y=47.8 },
        { id=4132, name="Operation: Death to Angerforge", faction="H", level=52, qlevel=58, giver="Warlord Goretooth", zone="Badlands", x=5.8, y=47.5 },
        { id=4063, name="The Rise of the Machines", faction="H", level=52, qlevel=58, giver="Lotwil Veriatus", zone="Badlands", x=25.9, y=44.9 },
        { id=3801, name="Dark Iron Legacy", faction="B", level=48, qlevel=52, giver="Franclorn Forgewright", inside=true },
        { id=3802, name="Dark Iron Legacy", faction="B", level=48, qlevel=52, giver="Franclorn Forgewright", inside=true, turnin="Monument of Franclorn Forgewright", tinside=true },
        { id=4136, name="Ribbly Screwspigot", faction="B", level=48, qlevel=53, giver="Yuka Screwspigot", zone="Burning Steppes", x=66.1, y=21.9 },
        { id=4123, name="The Heart of the Mountain", faction="B", level=50, qlevel=55, giver="Maxwort Uberglint", zone="Burning Steppes", x=65.2, y=23.9 },
        { id=4201, name="The Love Potion", faction="B", level=50, qlevel=54, giver="Mistress Nagmara", inside=true },
        { id=4024, name="A Taste of Flame", faction="B", level=52, qlevel=58, giver="Cyrus Therepentous", zone="Burning Steppes", x=95.1, y=31.6 },
        { id=7848, name="Attunement to the Core", faction="B", level=55, qlevel=60, giver="Lothos Riftwaker", inside=true },
    },
    ["Blackrock Spire"] = {
        { id=5089, name="General Drakkisath's Command", faction="A", level=55, qlevel=60, giver="General Drakkisath's Command", start="item", from="Overlord Wyrmthalak", inside=true, turnin="Marshal Maxwell", tzone="Burning Steppes", tx=84.7, ty=69.0 },
        { id=5081, name="Maxwell's Mission", faction="A", level=55, qlevel=60, giver="Marshal Maxwell", zone="Burning Steppes", x=84.7, y=69.0 },
        { id=5002, name="Message to Maxwell", faction="A", level=55, qlevel=59, giver="Bijou", inside=true, turnin="Marshal Maxwell", tzone="Burning Steppes", tx=84.7, ty=69.0 },
        { id=4701, name="Put Her Down", faction="A", level=55, qlevel=59, giver="Helendis Riverhorn", zone="Burning Steppes", x=85.8, y=69.0 },
        { id=4764, name="Doomrigger's Clasp", faction="A", level=57, qlevel=60, giver="Mayara Brightwing", zone="Burning Steppes", x=84.8, y=69.1 },
        { id=4982, name="Bijou's Belongings", faction="B", level=55, qlevel=59, giver="Bijou", inside=true },
        { id=4974, name="For The Horde!", faction="H", level=55, qlevel=60, giver="Thrall", zone="Orgrimmar", x=31.7, y=37.8 },
        { id=4981, name="Operative Bijou", faction="H", level=55, qlevel=59, giver="Lexlort", zone="Badlands", x=5.9, y=47.6, turnin="Bijou", tinside=true },
        { id=4724, name="The Pack Mistress", faction="H", level=55, qlevel=59, giver="Galamav the Marksman", zone="Badlands", x=6.0, y=47.7 },
        { id=4903, name="Warlord's Command", faction="H", level=55, qlevel=60, giver="Warlord Goretooth", zone="Badlands", x=5.8, y=47.5 },
        { id=4768, name="The Darkstone Tablet", faction="H", level=57, qlevel=60, giver="Shadowmage Vivian Lagrave", zone="Badlands", x=2.9, y=47.8 },
        { id=4788, name="The Final Tablets", faction="B", level=40, qlevel=58, giver="Prospector Ironboot", zone="Tanaris", x=66.9, y=24.0 },
        { id=4862, name="En-Ay-Es-Tee-Why", faction="B", level=55, qlevel=59, giver="Kibler", zone="Burning Steppes", x=65.9, y=21.9 },
        { id=4729, name="Kibler's Exotic Pets", faction="B", level=55, qlevel=59, giver="Kibler", zone="Burning Steppes", x=65.9, y=21.9 },
        { id=4866, name="Mother's Milk", faction="B", level=55, qlevel=60, giver="Ragged John", zone="Burning Steppes", x=65.0, y=23.8 },
        { id=4867, name="Urok Doomhowl", faction="B", level=55, qlevel=60, giver="Warosh", inside=true },
        { id=6821, name="Eye of the Emberseer", faction="B", level=56, qlevel=60, giver="Duke Hydraxis", zone="Azshara", x=79.3, y=73.7 },
        { id=4735, name="Egg Collection", faction="B", level=57, qlevel=60, giver="Tinkee Steamboil", zone="Burning Steppes", x=65.2, y=24.0 },
        { id=4734, name="Egg Freezing", faction="B", level=57, qlevel=60, giver="Tinkee Steamboil", zone="Burning Steppes", x=65.2, y=24.0 },
        { id=4742, name="Seal of Ascension", faction="B", level=57, qlevel=60, giver="Vaelan", inside=true },
    },
    ["Scholomance"] = {
        { id=5343, name="Barov Family Fortune", faction="A", level=52, qlevel=60, giver="Weldon Barov", zone="Western Plaguelands", x=43.5, y=83.7 },
        { id=5505, name="The Key to Scholomance", faction="A", level=55, qlevel=60, giver="Alchemist Arbington", zone="Western Plaguelands", x=42.7, y=83.8 },
        { id=5341, name="Barov Family Fortune", faction="H", level=52, qlevel=60, giver="Alexi Barov", zone="Tirisfal Glades", x=83.1, y=71.6 },
        { id=5511, name="The Key to Scholomance", faction="H", level=55, qlevel=60, giver="High Executor Derrington", zone="Tirisfal Glades", x=83.1, y=68.9 },
        { id=5382, name="Doctor Theolen Krastinov, the Butcher", faction="B", level=55, qlevel=60, giver="Eva Sarkhoff", zone="Western Plaguelands", x=70.2, y=73.7 },
        { id=5384, name="Kirtonos the Herald", faction="B", level=55, qlevel=60, giver="Eva Sarkhoff", zone="Western Plaguelands", x=70.2, y=73.7 },
        { id=5515, name="Krastinov's Bag of Horrors", faction="B", level=55, qlevel=60, giver="Eva Sarkhoff", zone="Western Plaguelands", x=70.2, y=73.7 },
        { id=5529, name="Plagued Hatchlings", faction="B", level=55, qlevel=58, giver="Betina Bigglezink", zone="Eastern Plaguelands", x=71.7, y=49.9 },
        { id=4771, name="Dawn's Gambit", faction="B", level=57, qlevel=60, giver="Betina Bigglezink", zone="Eastern Plaguelands", x=71.7, y=49.9 },
        { id=5466, name="The Lich, Ras Frostwhisper", faction="B", level=57, qlevel=60, giver="Magistrate Marduke", zone="Western Plaguelands", x=70.6, y=74.1 },
    },
    ["Stratholme"] = {
        { id=6163, name="Ramstein", faction="H", level=56, qlevel=60, giver="Nathanos Blightcaller", zone="Eastern Plaguelands", x=22.2, y=63.5 },
        { id=5848, name="Of Love and Family", faction="B", level=52, qlevel=60, giver="Artist Renfray", zone="Western Plaguelands", x=65.8, y=75.4, turnin="Tirion Fordring", tzone="Eastern Plaguelands", tx=5.2, ty=35.6 },
        { id=5263, name="Above and Beyond", faction="B", level=55, qlevel=60, giver="Duke Nicholas Zverenhoff", zone="Eastern Plaguelands", x=71.6, y=50.1 },
        { id=5125, name="Aurius' Reckoning", faction="B", level=55, qlevel=60, giver="Aurius", inside=true },
        { id=5243, name="Houses of the Holy", faction="B", level=55, qlevel=60, giver="Leonid Barthalomew the Revered", zone="Eastern Plaguelands", x=71.9, y=48.3 },
        { id=5213, name="The Active Agent", faction="B", level=55, qlevel=60, giver="Betina Bigglezink", zone="Eastern Plaguelands", x=71.7, y=49.9 },
        { id=5251, name="The Archivist", faction="B", level=55, qlevel=60, giver="Duke Nicholas Zverenhoff", zone="Eastern Plaguelands", x=71.6, y=50.1 },
        { id=5212, name="The Flesh Does Not Lie", faction="B", level=55, qlevel=60, giver="Betina Bigglezink", zone="Eastern Plaguelands", x=71.7, y=49.9 },
        { id=5214, name="The Great Ezra Grimm", faction="B", level=55, qlevel=60, giver="Smokey LaRue", zone="Eastern Plaguelands", x=70.9, y=48.4 },
        { id=5122, name="The Medallion of Faith", faction="B", level=55, qlevel=60, giver="Aurius", inside=true },
        { id=5282, name="The Restless Souls", faction="B", level=55, qlevel=60, giver="Egan", zone="Eastern Plaguelands", x=11.4, y=26.6 },
        { id=5262, name="The Truth Comes Crashing Down", faction="B", level=55, qlevel=60, giver="Head of Balnazzar", start="item", from="Balnazzar", inside=true, turnin="Duke Nicholas Zverenhoff", tzone="Eastern Plaguelands", tx=71.6, ty=50.1 },
        { id=5463, name="Menethil's Gift", faction="B", level=57, qlevel=60, giver="Leonid Barthalomew the Revered", zone="Eastern Plaguelands", x=71.9, y=48.3, turnin="Menethil's Gift", tinside=true },
    },
    ["Dire Maul"] = {
        { id=7482, name="Elven Legends", faction="A", level=54, qlevel=60, giver="Scholar Runethorn", zone="Feralas", x=31.6, y=43.5 },
        { id=7488, name="Lethtendris's Web", faction="A", level=54, qlevel=57, giver="Latronicus Moonspear", zone="Feralas", x=30.4, y=46.2 },
        { id=7481, name="Elven Legends", faction="H", level=54, qlevel=60, giver="Sage Korolusk", zone="Feralas", x=75.2, y=43.8 },
        { id=7489, name="Lethtendris's Web", faction="H", level=54, qlevel=57, giver="Talo Thornhoof", zone="Feralas", x=76.2, y=43.8 },
        { id=7441, name="Pusillin and the Elder Azj'Tordin", faction="B", level=54, qlevel=58, giver="Azj'Tordin", zone="Feralas", x=76.9, y=37.4 },
        { id=1193, name="A Broken Trap", faction="B", level=56, qlevel=60, giver="Broken Trap", start="object", inside=true },
        { id=5526, name="Shards of the Felvine", faction="B", level=56, qlevel=60, giver="Rabine Saturna", zone="Moonglade", x=51.7, y=45.1 },
        { id=5518, name="The Gordok Ogre Suit", faction="B", level=56, qlevel=60, giver="Knot Thimblejack", inside=true },
        { id=7461, name="The Madness Within", faction="B", level=56, qlevel=60, giver="Shen'dralar Ancient", inside=true },
        { id=7877, name="The Treasure of the Shen'dralar", faction="B", level=56, qlevel=60, giver="Shen'dralar Ancient", inside=true, turnin="Treasure of the Shen'dralar", tinside=true },
        { id=7703, name="Unfinished Gordok Business", faction="B", level=56, qlevel=60, giver="Captain Kromcrush", inside=true, at="Captain Kromcrush" },
        { id=5525, name="Free Knot!", faction="B", level=57, qlevel=60, giver="Knot Thimblejack", inside=true },
        { id=7463, name="Arcane Refreshment", faction="B", level=60, qlevel=60, classes="Mage", giver="Lorekeeper Lydros", inside=true },
    },
    ["The Hall of Thanes"] = {
        { id=96393, name="Old Ironforge Incursion", faction="A", level=9, giver="Dark Iron Map", start="item", from="Dark Iron Spy", zone="Dun Morogh", x=76.7, y=60.7, turnin="King Magni Bronzebeard", tzone="Ironforge", tx=39.1, ty=56.2, note="Loot Durgen Dirgehammer's Head from the last boss" },
        { id=98423, name="The Treaty of Understanding", faction="A", level=9, giver="Treaty of Understanding", start="object", inside=true, turnin="King Magni Bronzebeard", tzone="Ironforge", tx=39.1, ty=56.2, note="Tablet in the final boss arena, behind the vault door" },
        { id=96395, name="An Ancient Grudge", faction="A", level=10, giver="Ghostly Attendant", inside=true, note="Second room. Kill Faldrim Anvilmar, the first boss" },
        { id=96403, name="Important Heirlooms", faction="A", level=10, giver="Thom Filch", zone="Ironforge", x=27.6, y=47.8, approx=true, note="At the bridge into the dungeon. 8 Dwarven Heirlooms inside" },
        { id=96394, name="The Restless Dead", faction="A", level=10, giver="Afadra Dunwall", inside=true, note="Up the stairs on the way in" },
    },
    ["Ruins of Lordaeron"] = {
        { id=92415, name="Remember That I Love You", faction="A", level=15, giver="Crumpled Paper", start="item", inside=true, turnin="Orphan Matron Nightingale", tzone="Stormwind City", tx=56.2, ty=54.0, note="Paper beside Edward Heartweaver's body in Rath'mael's graveyard; then Avette Fellwood in Darkshire 73.1, 44.6" },
        { id=95250, name="Abominable Creatures", faction="A", level=16, giver="Captain Truman", inside=true, note="Head of The Baron" },
        { id=95195, name="Bloodied Insignia", faction="A", level=16, giver="Bloodied Insignia", start="item", from="undead inside", inside=true, turnin="General Marcus Jonathan", tzone="Stormwind City", tx=69.0, ty=82.8, note="Collect 10 Bloodied Insignias" },
        { id=95204, name="Crest of Lordaeron", faction="A", level=16, giver="Crest of Lordaeron", start="item", inside=true, turnin="Lady Dena Kennedy", tzone="Stormwind City", tx=69.2, ty=27.7, note="The crest lies at a random spot inside" },
        { id=92401, name="A Frightened Request", faction="H", level=15, giver="Tabetha Heartweaver", zone="Silverpine Forest", x=44.6, y=42.9, note="Walk up to Edward Heartweaver's body in the west of Rath'mael's graveyard" },
        { id=92421, name="Light's Justice", faction="H", level=15, giver="Morbin Lightbane", zone="Undercity", x=57.8, y=89.7, note="25 Intact Limbs from undead inside" },
        { id=92422, name="The Wrath of Rath'mael", faction="H", level=15, giver="Deathguard Kristof", zone="Tirisfal Glades", x=65.2, y=60.1, note="Kill Rath'mael in the graveyard at the end" },
        { id=95189, name="Crest of Lordaeron", faction="H", level=16, giver="Crest of Lordaeron", start="item", inside=true, turnin="Oran Snakewrithe", tzone="Undercity", tx=73.3, ty=32.6, note="The crest lies at a random spot inside" },
        { id=95216, name="The New Plague", faction="H", level=16, giver="Theodore Griffs", zone="Undercity", x=46.7, y=71.9, note="Highly Toxic Strain from Witherfang, the first boss" },
        { id=97288, name="Unending Torment", faction="H", level=16, giver="Abominable Head", start="item", from="The Baron", inside=true, turnin="Master Apothecary Faranell", tzone="Undercity", tx=49.2, ty=69.9, note="Several steps in Undercity after the drop" },
    },
    ["Excavation Site: Wetlands"] = {
        { id=98815, name="Highland Hides", faction="A", level=24, giver="James Halloran", zone="Wetlands", x=8.6, y=55.7, note="4 Thicket Raptor Hides near Shadetooth. The guide says this one was bugged in the beta" },
        { id=95646, name="Horrors in the Highland", faction="A", level=24, giver="Rethiel the Greenwarden", zone="Wetlands", x=56.3, y=40.3, note="Horrible Rootcore from the Highland Horror, the third boss" },
        { id=95810, name="Lost Relic Carry", faction="A", level=24, giver="Titan Relic", start="item", from="Relic Guardian", inside=true, turnin="Prospector Whelgar", tzone="Wetlands", tx=38.8, ty=52.3, note="Then Prehistoric Prism for High Explorer Magellas, Ironforge 69.4, 19.1" },
        { id=95647, name="Lost in the Thicket Things", faction="A", level=24, giver="Caitlin Grassman", zone="Wetlands", x=11.9, y=58.8, turnin="Ardin", tinside=true, note="Ardin stands on the wooden structure near the Site of the Guardian; leads to Heartwoven" },
        { id=95772, name="Songblade Search", faction="A", level=24, giver="Dorin Songblade", zone="Redridge Mountains", x=25.8, y=46.4, note="Daewyn's body is in a tent in the Dragonmaw area after Shadetooth; leads to Fallen in the Fen" },
        { id=95697, name="Changing Tastes", faction="H", level=24, giver="Borstan", zone="Orgrimmar", x=57.3, y=53.3, note="The Drag, upper floor. 4 Thicket Raptor Meat" },
        { id=95664, name="Elder Knowledge", faction="H", level=24, giver="Titan Relic", start="item", from="Relic Guardian", inside=true, turnin="Bashana Runetotem", tzone="Thunder Bluff", tx=70.8, ty=33.7, note="Then Earthen Echo for Muln Earthfury, Mulgore 33.4, 22.5" },
        { id=95682, name="Open the Maw", faction="H", level=24, giver="Deathstalker Agent", zone="Wetlands", x=51.4, y=59.2, note="Dragonmaw Saboteurs, Warders and the Dispatch from a Thaumaturgist" },
    },
    -- Quest list from the warcrafttavern guide, objectives from Wowhead (Nov 2026).
    -- Neither names a giver: the givers here are the NPCs who speak in the quest
    -- text, at their classic spots (approx), unverified in game.
    ["The Drowned City"] = {
        { id=95787, name="Take Two With Water", faction="A", level=30, giver="Loremaster Dibbs", zone="Hillsbrad Foothills", x=50.6, y=57.1, note="Southshore. Use the hide and charcoal on the four Tablets of I'lalai inside" },
        { id=95788, name="Magics of the Drowned City", faction="A", level=30, giver="Loremaster Dibbs", zone="Hillsbrad Foothills", x=50.6, y=57.1, note="Southshore. 5 I'lalai Fetishes from the trolls inside" },
        { id=97130, name="Ancient Gurubashi Secrets", faction="A", level=34, giver="Archmage Timear", zone="Alterac Mountains", note="Dalaran, outside the Violet Hold. Ancient Gurubashi Idol from the most powerful priest inside; Kirin Tor quest" },
        { id=95775, name="The Drowned City", faction="H", level=30, giver="Kin'weelay", zone="Stranglethorn Vale", x=32.2, y=27.7, approx=true, note="Grom'gol. Rubbings of the four Tablets of I'lalai inside" },
        { id=95776, name="The Only Good Brinescale...", faction="H", level=30, giver="Commander Aggro'gosh", zone="Stranglethorn Vale", x=32.2, y=28.9, note="Grom'gol. Slay Var'Taka. Reward: Tidesoaked Leggings or Naga Priestess's Mantle" },
        { id=96774, name="Ancient Gurubashi Idol", faction="H", level=30, giver="Mazu'kon", zone="Mulgore", x=32.5, y=20.7, note="Ancient Gurubashi Idol from the most powerful priest inside" },
        { id=95789, name="Shady Saltseers", faction="B", level=34, giver="Krazek", zone="Stranglethorn Vale", x=27.0, y=77.2, note="Booty Bay. 10 Voodoo-Infused Artifacts from Saltseer pirates. Reward: Rusted Troll War Belt or Saltseer's Helm" },
        { id=95791, name="The Saltseer Captain", faction="B", level=34, giver="Krazek", zone="Stranglethorn Vale", x=27.0, y=77.2, approx=true, note="Booty Bay (giver guessed). Slay 3 Saltseer Coroners and Captain Dreadrise. Reward: Mutinous Cuffs or South Seas Shroud" },
    },
    -- Quest list from the warcrafttavern and mmonster.co guides; givers, spots,
    -- levels and prerequisites from bindonforever.com (QuestieDB data), text and
    -- rewards from foreverchanges.pro (Nov 2026). Unverified in game.
    ["Krol'dok Stronghold"] = {
        { id=94982, name="Eye of Mugg", faction="A", level=40, qlevel=45, giver="Demar Brant", zone="Riverglades", x=66.7, y=81.0, note="Farholde Keep. Eye of Mugg from Overlord Mugg, the last boss. Reward: Rock on Stick, Bigger Rock on Bigger Stick or Stick No Rock" },
        { id=94984, name="Tome of Twilight", faction="A", level=39, qlevel=44, giver="Ashe Amberhall", zone="Riverglades", x=66.8, y=81.1, note="Farholde Keep. Kill Nar'gurk, the ogre magi in the summoning circle up the left fork, for the Tome" },
        { id=94983, name="Twilight Mementos", faction="A", level=38, qlevel=42, giver="Sergeant Riftan", zone="Riverglades", x=30.7, y=49.1, note="Twilight's Shroud. 8 Cultist Bangles from the Twilight's Hammer inside. Then Lingering Essence and Curios of Curiosity in Farholde Keep" },
        { id=96771, name="Vengeance of the Highborne", faction="A", level=37, qlevel=45, giver="Ranath Nightstride", zone="Alterac Mountains", x=17.8, y=66.0, note="Dalaran. Slay Zalfan Moonshadow, a Twilight Warlock on the left fork after Tunk's forge; Kirin Tor quest" },
        { id=94980, name="Krol'dok Moulding", faction="A", level=38, qlevel=41, giver="Krol'dok Moulding", start="item", from="Tunk", inside=true, turnin="Alphonse Dumas", tzone="Riverglades", tx=64.5, ty=82.0, note="Tunk the blacksmith stands at a forge where the road curves left after War Handler Ashka. Then Key Ingredients (4 Thick Leather, 12 Iron Bars) gives the Krol'dok Compound Key" },
        { id=94968, name="Eye of Mugg", faction="H", level=40, qlevel=45, giver="Krom'rosh", zone="Riverglades", x=59.4, y=45.6, note="Rog'mar. Eye of Mugg from Overlord Mugg, the last boss. Reward: Rock on Stick, Bigger Rock on Bigger Stick or Stick No Rock" },
        { id=94972, name="Tome of Twilight", faction="H", level=39, qlevel=44, giver="Tran'gul", zone="Riverglades", x=59.5, y=44.0, note="Rog'mar. The Tome of Twilight from Nar'gurk, the ogre magi in the summoning circle up the left fork" },
        { id=94975, name="A Token of Vengeance", faction="H", level=38, qlevel=42, giver="Da'grosh", zone="Riverglades", x=33.5, y=37.9, note="Twilight's Shroud. 15 Cultist Ears from the Twilight's Hammer inside" },
        { id=94973, name="Krol'dok Moulding", faction="H", level=38, qlevel=41, giver="Krol'dok Moulding", start="item", from="Tunk", inside=true, turnin="Kreza Darkthorn", tzone="Riverglades", tx=59.9, ty=46.0, note="Tunk the blacksmith stands at a forge where the road curves left after War Handler Ashka. Then Key Ingredients (4 Thick Leather, 12 Iron Bars) gives the Krol'dok Compound Key" },
    },
    -- Quest list from the method.gg and outof.games guides; givers, spots,
    -- levels and prerequisites from bindonforever.com (QuestieDB data), Dec
    -- 2026. Unverified in game.
    ["Alcaz Prison"] = {
        { id=96772, name="The Dragon's Journal", faction="A", level=46, qlevel=53, giver="Archmage Lan'dalock", zone="Alterac Mountains", x=15.3, y=73.9, note="Dalaran. Zarla's Journal from Blazeroar, the last boss" },
        { id=96381, name="A Bit of Wet Work", faction="A", level=48, qlevel=53, giver="Sully McCleary", zone="Dustwallow Marsh", x=63.5, y=42.3, note="Theramore Isle. 15 Strashaz Soldiers, 8 Strashaz Enchantresses and the head of Tidemistress Ca'zass, the first boss; may need more than one run. Reward: Theramore Defender's Gauntlets, Marshdweller's Pants or Naga Scale Spaulders" },
        { id=95262, name="The Secret Prison", faction="A", level=48, qlevel=53, giver="Sully McCleary", zone="Dustwallow Marsh", x=63.5, y=42.3, turnin="Perfumed Note", tinside=true, note="Theramore Isle. Kill Blazeroar, the last boss, then click the Perfumed Note on the ground. Then Somber News to Sully and Shaw Needs To Know to Mathias Shaw in Stormwind. Reward: Fatebound Buckler, Courier's Clasp or Dustwallow Dirk" },
        { id=96332, name="A Little Payback", faction="H", level=48, qlevel=53, giver="Sergeant Ulka", zone="Dustwallow Marsh", x=70.3, y=18.9, note="Alcaz Island. 15 Strashaz Soldiers, 8 Strashaz Enchantresses and the head of Tidemistress Ca'zass, the first boss; may need more than one run" },
        { id=96334, name="Blood Red Bandanas", faction="H", level=48, qlevel=53, giver="Sergeant Ulka", zone="Dustwallow Marsh", x=70.3, y=18.9, turnin="Eitrigg", tzone="Orgrimmar", tx=34.3, ty=39.4, note="Alcaz Island. 8 Blood Red Bandanas from the human guards (Alcaz Jailers, Chaplains, Defias). Reward: Bloodsplattered Bandana or Makeshift Belt" },
        { id=95309, name="No Orc Left Behind", faction="H", level=48, qlevel=53, giver="Sergeant Ulka", zone="Dustwallow Marsh", x=70.3, y=18.9, turnin="Commander Folkar", tinside=true, note="Alcaz Island. Kill Katerina the Cleaner; Commander Folkar is in her room. Then The Honor of the Kor'kron: kill Blazeroar, click the Perfumed Note, back to Folkar, then Thrall. Reward: Fatebound Buckler, Courier's Clasp or Dustwallow Dirk" },
        { id=96335, name="The Man in the Iron Chains", faction="B", level=48, giver="Mason Connery", inside=true, note="Mason Connery sits in a cell after Blazeroar. Do NOT kill The Questioner before you take it: his Ornate Shackle Key opens the cell. Then More Valuable than Gold (loose floorboard, Moonbrook Inn, Westfall 43.7, 67.8) and State Secrets" },
    },
}

-- Look up by the dungeon key BossNav uses everywhere (Norm of the name).
local QUESTS_BY_KEY = {}
for name, list in pairs(QUESTS) do QUESTS_BY_KEY[Norm(name)] = list end

-- A quest's chain as rows: copies of the steps that know their quest
-- ("chainOf"), their place in the chain and the faction they are for.
local function ChainRows(q, ids, faction)
    local rows = {}
    for i, id in ipairs(ids) do
        local c = {}
        for k, v in pairs(CHAIN_STEPS[id] or { id = id, name = "quest " .. id, level = q.level }) do c[k] = v end
        c.faction, c.chainOf, c.step, c.steps = faction, q, i, #ids
        rows[i] = c
    end
    return rows
end

-- Each quest gets what it needs first (after / afterAny) and its chain.
for _, list in pairs(QUESTS) do
    for _, q in ipairs(list) do
        local needs = NEEDS[q.id]
        if needs then q.after, q.afterAny = needs.after, needs.afterAny end
        local ids = CHAINS[q.id]
        if ids and ids.A then
            q.chainA = ChainRows(q, ids.A, "A")
            q.chainH = ChainRows(q, ids.H, "H")
        elseif ids then
            q.chain = ChainRows(q, ids, q.faction)
        end
    end
end

-- Quest ID -> the dungeon quests whose chain has it as a step, so a quest
-- can show the steps after it as well as before (BossNav_QuestFullChain.lua).
local CHAIN_ENDS = {}
local function AddEnds(q, rows)
    for _, step in ipairs(rows or {}) do
        CHAIN_ENDS[step.id] = CHAIN_ENDS[step.id] or {}
        table.insert(CHAIN_ENDS[step.id], q)
    end
end
for _, list in pairs(QUESTS) do
    for _, q in ipairs(list) do
        AddEnds(q, q.chain); AddEnds(q, q.chainA); AddEnds(q, q.chainH)
    end
end

-- The quests of a dungeon config, or an empty list.
local function DungeonQuests(cfg)
    return cfg and QUESTS_BY_KEY[cfg.key] or {}
end

-- Every quest ID the data knows, and the quest names that more than one of
-- them share ("The Defias Brotherhood" is seven quests). A shared name
-- cannot tell its quests apart in your quest log (BossNav_QuestLog.lua).
local KNOWN_IDS, SHARED_NAMES = {}, {}
local function PlainName(name)
    return type(name) == "string" and (name:lower():gsub("^%s+", ""):gsub("%s+$", "")) or nil
end
local idOfName = {}
local function AddKnown(q)
    if not (q and q.id) then return end
    KNOWN_IDS[q.id] = true
    local n = PlainName(q.name)
    if not n then return end
    if idOfName[n] and idOfName[n] ~= q.id then SHARED_NAMES[n] = true end
    idOfName[n] = idOfName[n] or q.id
end
for _, list in pairs(QUESTS) do
    for _, q in ipairs(list) do AddKnown(q) end
end
for _, step in pairs(CHAIN_STEPS) do AddKnown(step) end

-- shared with the other BossNav files
ns.QUEST_KNOWN_IDS = KNOWN_IDS
ns.QUEST_SHARED_NAMES = SHARED_NAMES
ns.QuestPlainName = PlainName
ns.DungeonQuests = DungeonQuests
ns.QUEST_CHAIN_ENDS = CHAIN_ENDS
