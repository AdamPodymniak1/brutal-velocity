class_name DevConsole
extends CanvasLayer


@export var player_path: NodePath

var _player: PlayerController
var _is_open: bool = false
var _panel: PanelContainer
var _output: RichTextLabel
var _cmd_input: LineEdit
var _chip_flow: HFlowContainer
var _chip_scroll: ScrollContainer
var _chip_note: Label
var _history: Array[String] = []
var _history_idx: int = -1
var _map_mode: String = "all"

const LOCATIONS: Array[Dictionary] = [
	{"id": "sandbox_spawn", "label": "Sandbox: Spawn Plaza", "pos": Vector3(0.0, 0.02, 8.0), "yaw": 0.0, "course": false},
	{"id": "sandbox_perks", "label": "Sandbox: Perk Gallery", "pos": Vector3(0.0, 0.02, 3.0), "yaw": 0.0, "course": false},
	{"id": "sandbox_runway", "label": "Sandbox: Lane 1 Runway", "pos": Vector3(0.0, 0.02, -10.0), "yaw": 0.0, "course": false},
	{"id": "sandbox_slide", "label": "Sandbox: Lane 2 Slide & Chute", "pos": Vector3(24.0, 0.02, -6.0), "yaw": 0.0, "course": false},
	{"id": "sandbox_rails", "label": "Sandbox: Lane 3 Rails & Grapple", "pos": Vector3(54.0, 0.02, -6.0), "yaw": 0.0, "course": false},
	{"id": "sandbox_wallcap", "label": "Sandbox: Lane 4 Wall-Run Cap", "pos": Vector3(-24.0, 0.02, -6.0), "yaw": 0.0, "course": false},
	{"id": "sandbox_wallkick", "label": "Sandbox: Lane 5 Wall-Kick Corridor", "pos": Vector3(-50.0, 0.02, -6.0), "yaw": 0.0, "course": false},
]

const LEVEL_2_LOCATIONS: Array[Dictionary] = [
	{"id": "l1_hall", "label": "Level 1: 1. The Day Room", "pos": Vector3(0.0, 0.05, 3830.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_wing", "label": "Level 1: 2. The Long Roof", "pos": Vector3(0.0, 0.05, 3790.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_ward", "label": "Level 1: 3. Hanging Ward (CP1)", "pos": Vector3(3.0, -18.95, 3622.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_yard", "label": "Level 1: 4. The Workshop, Mine Practice (CP2)", "pos": Vector3(0.0, -39.95, 3406.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_blast", "label": "Level 1: 5. Jump Mines (CP3)", "pos": Vector3(0.0, -33.75, 3370.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_rocket", "label": "Level 1: 6. Rocket Ride (CP5)", "pos": Vector3(0.0, -47.75, 3046.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_baths", "label": "Level 1: Arena 1: The Baths (CP6)", "pos": Vector3(0.0, -51.75, 2762.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_glide", "label": "Level 1: 7. Glide (CP7)", "pos": Vector3(6.0, -67.75, 2512.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_chimney", "label": "Level 1: 8. The Steam Shaft (CP8)", "pos": Vector3(10.0, -93.75, 2296.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_glidetop", "label": "Level 1: 9. Over the Roofs (CP9)", "pos": Vector3(10.0, -63.75, 2234.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_ring", "label": "Level 1: Arena 2: The Roundhouse (CP10)", "pos": Vector3(6.0, -87.75, 1991.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_flight", "label": "Level 1: 10. The Long Flight (CP11)", "pos": Vector3(6.0, -87.75, 1866.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_flightb", "label": "Level 1: 11. Laser Alley (CP12)", "pos": Vector3(6.0, -141.75, 1558.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_turn", "label": "Level 1: 12. The Turn (CP13)", "pos": Vector3(6.0, -149.75, 1350.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_ram", "label": "Level 1: 13. Wrecking Ball (CP14)", "pos": Vector3(136.0, -153.75, 1224.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_rows", "label": "Level 1: 14. Three Doors", "pos": Vector3(176.0, -209.65, 930.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_shaft", "label": "Level 1: 15. The Shaft", "pos": Vector3(176.0, -238.75, 770.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_gallery", "label": "Level 1: Arena 3: The School (CP15)", "pos": Vector3(167.0, -315.25, 666.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_blink", "label": "Level 1: 16. Blink Orb (CP16)", "pos": Vector3(167.0, -317.65, 412.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_blinkup", "label": "Level 1: 17. Through the Ceiling (CP17)", "pos": Vector3(167.0, -337.65, 262.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_bars", "label": "Level 1: 18. Three Windows (CP18)", "pos": Vector3(167.0, -321.65, 218.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_well", "label": "Level 1: Arena 4: Five Floors Down (CP19)", "pos": Vector3(167.0, -363.65, -126.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_night", "label": "Level 1: 19. Lights Out (CP20)", "pos": Vector3(186.0, -387.65, -240.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_nightfall", "label": "Level 1: 20. The Drop (CP21)", "pos": Vector3(189.0, -393.65, -364.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_atrium", "label": "Level 1: Arena 5: The House of Culture (CP22)", "pos": Vector3(186.0, -474.15, -573.2), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_stacks", "label": "Level 1: 21. The Stacks (CP23)", "pos": Vector3(186.0, -474.15, -670.8), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_silos", "label": "Level 1: 22. The Water Towers (CP24)", "pos": Vector3(180.0, -483.15, -875.8), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_stacksrail", "label": "Level 1: 23. Stacks: Three Rails (CP25)", "pos": Vector3(186.0, -526.15, -1128.8), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_estate", "label": "Level 1: Arena 6: Communal Flats (CP26)", "pos": Vector3(186.0, -548.15, -1338.8), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_spill", "label": "Level 1: 24. The Spillway (CP27)", "pos": Vector3(186.0, -561.15, -1580.8), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_spillmid", "label": "Level 1: 25. Spillway: Narrow (CP28)", "pos": Vector3(183.0, -633.15, -1926.8), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_spillpad", "label": "Level 1: 26. Spillway: Thin Line (CP29)", "pos": Vector3(194.0, -735.15, -2363.8), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_court", "label": "Level 1: Arena 7: The House That Moves (CP30)", "pos": Vector3(193.0, -768.15, -2646.2), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_run", "label": "Level 1: 27. The Last Run (CP31)", "pos": Vector3(193.0, -768.15, -2792.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_runrail", "label": "Level 1: 28. Last Run: Rails (CP32)", "pos": Vector3(193.0, -803.75, -3010.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_runram", "label": "Level 1: 29. Last Run: Doors (CP33)", "pos": Vector3(193.0, -821.75, -3153.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_dash", "label": "Level 1: 30. Last Run: The Dash (CP35)", "pos": Vector3(193.0, -839.75, -3280.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_dashpad", "label": "Level 1: 31. Last Run: Spiral (CP36)", "pos": Vector3(193.0, -907.75, -3604.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_runblink", "label": "Level 1: 32. Last Run: Bars (CP34)", "pos": Vector3(193.0, -839.75, -3268.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_runglide", "label": "Level 1: 33. Last Run: Glide (CP37)", "pos": Vector3(189.0, -944.75, -3992.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_runrocket", "label": "Level 1: 34. Last Run: Rocket (CP38)", "pos": Vector3(193.0, -942.75, -4136.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l1_end", "label": "Level 1: The Lift", "pos": Vector3(193.0, -991.75, -4594.0), "yaw": 0.0, "course": false, "cid": 0},
]
const WIP_LOCATIONS: Array[Dictionary] = [
	{"id": "wip_start", "label": "WIP: 1. The Lift", "pos": Vector3(0.0, 0.05, 50.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "wip_end", "label": "WIP: The Lift Up", "pos": Vector3(0.0, 0.05, 2.0), "yaw": 0.0, "course": false, "cid": 0},
]

const LEVEL_3_LOCATIONS: Array[Dictionary] = [
	{"id": "l2_lift", "label": "Level 2: 1. The Lift", "pos": Vector3(0.0, 0.05, 1910.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l2_hall", "label": "Level 2: 2. It Crawls", "pos": Vector3(0.0, 0.05, 1856.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l2_hod", "label": "Level 2: 3. The Hatchery", "pos": Vector3(0.0, -0.85, 1788.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l2_loom", "label": "Level 2: 4. The Looms (CP2)", "pos": Vector3(0.0, -67.95, 1301.6), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l2_dry", "label": "Level 2: 5. The Dryer (CP4)", "pos": Vector3(0.0, -165.95, 300.8), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l2_dye", "label": "Level 2: 6. The Dye Works (CP5)", "pos": Vector3(0.0, -305.95, -71.2), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l2_pipe", "label": "Level 2: 7. The Pipe (CP7)", "pos": Vector3(0.0, -420.95, -1700.6), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l2_end", "label": "Level 2: The Lift Up (CP8)", "pos": Vector3(0.0, -441.95, -2073.6), "yaw": 0.0, "course": false, "cid": 0},
]

const LEVEL_7_LOCATIONS: Array[Dictionary] = [
	{"id": "l6_lift", "label": "Level 6: 1. The Vault", "pos": Vector3(0.0, 0.05, 2998.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_ward", "label": "Level 6: 2. The Ward (CP1)", "pos": Vector3(4.0, -1.55, 2836.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_shaft", "label": "Level 6: 3. The Shaft (CP2)", "pos": Vector3(4.0, -1.55, 2742.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_presses", "label": "Level 6: 4. The Presses (CP3)", "pos": Vector3(247.6, -43.55, 2330.9), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l6_quarters", "label": "Level 6: 5. The Quarters (CP4)", "pos": Vector3(-26.3, -116.75, 1929.1), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_water", "label": "Level 6: 6. The Waterworks (CP5)", "pos": Vector3(-26.3, -116.75, 1815.7), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_drains", "label": "Level 6: 7. The Drains (CP6)", "pos": Vector3(232.5, -191.75, 1177.6), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_pumps", "label": "Level 6: 8. The Pumps (CP7)", "pos": Vector3(433.3, -206.95, 612.3), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_pipe", "label": "Level 6: 9. The Crawl", "pos": Vector3(433.3, -206.95, 515.3), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_chapel", "label": "Level 6: 10. The Chapel (CP8)", "pos": Vector3(433.3, -208.35, 413.3), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_deep", "label": "Level 6: 11. The Deep Shaft (CP9)", "pos": Vector3(433.3, -208.35, 298.9), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_slope", "label": "Level 6: 12. The Presses Again (CP10)", "pos": Vector3(748.3, -203.45, -112.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_tower", "label": "Level 6: 13. The Tower (CP11)", "pos": Vector3(492.1, -224.45, -588.3), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l6_dark", "label": "Level 6: 14. The Last Shaft (CP12)", "pos": Vector3(803.4, -245.55, -922.3), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l6_engine", "label": "Level 6: 15. The Engine Room (CP13)", "pos": Vector3(645.7, -354.75, -1545.3), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l6_down", "label": "Level 6: 16. The Way Down (CP14)", "pos": Vector3(645.7, -354.75, -1653.5), "yaw": 0.0, "course": false, "cid": 0},
]
const LEVEL_11_LOCATIONS: Array[Dictionary] = [
	{"id": "l10_dock", "label": "Level 10: 1. The Ropeway", "pos": Vector3(0.00, 0.05, 2380.00), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_bridge", "label": "Level 10: 2. The Bridge", "pos": Vector3(0.00, 0.05, 2348.80), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_flats", "label": "Level 10: 3. The Flats", "pos": Vector3(0.00, 0.65, 2147.30), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_gusts", "label": "Level 10: 4. The Crosswind", "pos": Vector3(1.00, -3.05, 1661.50), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_block", "label": "Level 10: 5. The Tenement", "pos": Vector3(1.00, -5.45, 1414.50), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_turning", "label": "Level 10: 6. The Turning Flats", "pos": Vector3(1.00, 6.55, 1338.50), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_towers", "label": "Level 10: 7. The Hollow Towers", "pos": Vector3(10.40, 11.95, 976.50), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_hunt", "label": "Level 10: 8. The Rooftop Hunt", "pos": Vector3(10.40, -59.05, 512.14), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_boiler", "label": "Level 10: 9. The Boiler House", "pos": Vector3(10.40, -52.05, -88.86), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_clinic", "label": "Level 10: 10. The Clinic", "pos": Vector3(25.28, -58.22, -277.70), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_facade", "label": "Level 10: 11. The Long Facade", "pos": Vector3(25.28, -52.22, -363.70), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_roofs", "label": "Level 10: 12. The Roofs", "pos": Vector3(8.83, -43.19, -788.75), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_up", "label": "Level 10: 13. The High Line", "pos": Vector3(8.83, -43.19, -884.75), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l10_station", "label": "Level 10: 14. The Upper Station", "pos": Vector3(6.83, -8.39, -1667.75), "yaw": 0.0, "course": false, "cid": 0},
]
const LEVEL_12_LOCATIONS: Array[Dictionary] = [
	{"id": "l11_bridge", "label": "Level 11: 1. The Service Bridge", "pos": Vector3(0.00, 0.05, 2380.00), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_observatory", "label": "Level 11: 2. The Observatory", "pos": Vector3(0.00, 0.05, 2355.30), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_dishes", "label": "Level 11: 3. The Dishes", "pos": Vector3(0.00, -6.55, 2082.30), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_antennas", "label": "Level 11: 4. The Antenna Field", "pos": Vector3(4.20, -6.55, 1644.32), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_array", "label": "Level 11: 5. The Great Array", "pos": Vector3(4.20, -43.15, 1111.08), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_relay", "label": "Level 11: 6. The Relay Blocks", "pos": Vector3(-18.25, -28.92, 604.73), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_lines", "label": "Level 11: 7. The Power Lines", "pos": Vector3(-18.25, -73.95, 56.13), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_last", "label": "Level 11: 8. The Last Run", "pos": Vector3(-18.25, -34.52, -627.27), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_receiver", "label": "Level 11: 9. The Receiver", "pos": Vector3(-31.65, -17.02, -1334.24), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l11_station", "label": "Level 11: 10. The Station", "pos": Vector3(-31.65, -17.02, -1420.34), "yaw": 0.0, "course": false, "cid": 0},
]

const LEVEL_10_LOCATIONS: Array[Dictionary] = [
	{"id": "l9_door", "label": "Level 9: 1. The Locked Door", "pos": Vector3(0.00, 0.05, 2383.50), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_boots", "label": "Level 9: 2. The Spiked Boots", "pos": Vector3(0.00, 0.05, 2358.00), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_wall", "label": "Level 9: 3. The Climbing Mesh", "pos": Vector3(0.00, 0.05, 2337.40), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_side", "label": "Level 9: 4. The Twisted Mesh (CP1)", "pos": Vector3(0.00, 12.05, 2292.20), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_roof", "label": "Level 9: 5. The Ceiling (CP2)", "pos": Vector3(0.00, 12.05, 2233.00), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_leap", "label": "Level 9: 6. The Two Walls (CP3)", "pos": Vector3(0.00, 12.05, 2158.80), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_gate", "label": "Level 9: 7. The Exit Gate (CP4)", "pos": Vector3(-4.00, 9.05, 2087.60), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_out", "label": "Level 9: 8. Emptied Foodhouse", "pos": Vector3(-4.00, 9.05, 2051.60), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_ice", "label": "Level 9: 9. The Ice Slabs", "pos": Vector3(-4.00, 9.05, 2015.60), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_pipe", "label": "Level 9: 10. The Frozen Pipes (CP5)", "pos": Vector3(-1.20, 0.25, 1726.10), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_store", "label": "Level 9: 11. The Cold Store (CP6)", "pos": Vector3(-32.00, 1.78, 1330.70), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_freeze", "label": "Level 9: 12. The Blast Freezer", "pos": Vector3(-32.00, 1.78, 1241.70), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_meat", "label": "Level 9: 13. The Carcass Line", "pos": Vector3(-33.00, -5.22, 974.20), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_brine", "label": "Level 9: 14. The Brine Hall", "pos": Vector3(-33.00, -5.22, 753.80), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_garage", "label": "Level 9: 15. The Motor Pool", "pos": Vector3(-33.00, -10.82, 554.80), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_mill", "label": "Level 9: 16. The Mill", "pos": Vector3(-33.00, -10.82, 480.80), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_shaft", "label": "Level 9: 17. The Steam Shaft", "pos": Vector3(-33.00, -12.82, 223.00), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_second", "label": "Level 9: 18. The Second District", "pos": Vector3(-7.00, -6.82, -151.70), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_battery", "label": "Level 9: 19. The Battery", "pos": Vector3(-15.00, -7.42, -192.30), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_chute", "label": "Level 9: 20. The Icefall", "pos": Vector3(-15.00, -7.42, -292.30), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_silo", "label": "Level 9: 21. The Silo Spiral", "pos": Vector3(-13.50, -26.02, -674.90), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_blocks", "label": "Level 9: 22. The Tower Blocks", "pos": Vector3(-36.55, -27.49, -1056.55), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_climb", "label": "Level 9: 23. The High Roofs", "pos": Vector3(-36.55, -17.49, -1174.55), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_station", "label": "Level 9: 24. The Ropeway", "pos": Vector3(-34.55, -0.49, -1404.65), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l9_end", "label": "Level 9: 25. The Cable Car", "pos": Vector3(-34.55, -0.49, -1499.65), "yaw": 0.0, "course": false, "cid": 0},
]


const LEVEL_9_LOCATIONS: Array[Dictionary] = [
	{"id": "l8_lift", "label": "Level 8: 1. The Lift", "pos": Vector3(0.0, 0.05, 2998.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l8_hall", "label": "Level 8: 2. The Hall of Hands", "pos": Vector3(0.0, 0.05, 2960.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l8_run", "label": "Level 8: 3. The First Run (CP1)", "pos": Vector3(0.0, 0.05, 2883.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l8_lanes", "label": "Level 8: 4. The Falling Lanes", "pos": Vector3(6.8, -8.95, 2700.2), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_wall", "label": "Level 8: 5. The Broken Wall", "pos": Vector3(244.8, -8.95, 2700.2), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_pistons", "label": "Level 8: 6. The Pistons", "pos": Vector3(322.6, -8.95, 2693.4), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l8_ceiling", "label": "Level 8: 7. The Ceiling", "pos": Vector3(344.6, -4.95, 2568.2), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_crates", "label": "Level 8: 8. The Crate Line (CP2)", "pos": Vector3(458.6, -20.95, 2568.2), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_belts", "label": "Level 8: 9. The Belts", "pos": Vector3(497.6, -25.11, 2365.2), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_walls", "label": "Level 8: 10. The Wrecking Run", "pos": Vector3(669.0, -25.11, 2358.4), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l8_shafts", "label": "Level 8: 11. The Turning Shafts", "pos": Vector3(685.0, -33.11, 2251.4), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_presses", "label": "Level 8: 12. The Presses (CP3)", "pos": Vector3(912.0, -31.61, 2251.4), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_glide", "label": "Level 8: 13. The Two Dives", "pos": Vector3(951.0, -48.61, 2023.2), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_pools", "label": "Level 8: 14. The Live Pools", "pos": Vector3(1232.7, -112.61, 1991.2), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l8_gate", "label": "Level 8: 15. The Timed Gate", "pos": Vector3(1239.5, -112.61, 1811.4), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_clock", "label": "Level 8: 16. The Clock (CP4)", "pos": Vector3(1328.5, -112.61, 1811.4), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_rocket", "label": "Level 8: 17. The Rocket Shaft", "pos": Vector3(1358.3, -107.61, 1568.7), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_leap", "label": "Level 8: 18. The Leap (CP5)", "pos": Vector3(1653.3, -109.61, 1568.7), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_sprint", "label": "Level 8: 19. The Last Sprint", "pos": Vector3(1698.3, -123.61, 1207.5), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l8_end", "label": "Level 8: 20. The Last Gate", "pos": Vector3(1893.3, -137.61, 1207.5), "yaw": -90.0, "course": false, "cid": 0},
]
const LEVEL_8_LOCATIONS: Array[Dictionary] = [
	{"id": "l7_lift", "label": "Level 7: 1. The Lift", "pos": Vector3(0.0, 0.05, 2998.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_vents", "label": "Level 7: 2. The Vents (CP1)", "pos": Vector3(0.0, 0.05, 2960.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_junction", "label": "Level 7: 3. The Junction (CP2)", "pos": Vector3(214.5, -12.95, 2757.6), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_power", "label": "Level 7: 4. The Power Pools (CP3)", "pos": Vector3(231.5, -17.95, 2675.1), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l7_channel", "label": "Level 7: 5. The Channels (CP4)", "pos": Vector3(571.5, -44.95, 2630.1), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_lock", "label": "Level 7: 6. The Flooding Tunnels (CP5)", "pos": Vector3(542.5, -74.95, 2329.4), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_cistern", "label": "Level 7: 7. The Cistern (CP6)", "pos": Vector3(473.0, -64.15, 2329.4), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_font", "label": "Level 7: 8. The Baptistery (CP7)", "pos": Vector3(32.6, -44.85, 2329.4), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_boards", "label": "Level 7: 9. The Boarded Shaft (CP8)", "pos": Vector3(-40.8, -26.25, 2298.1), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_windows", "label": "Level 7: 10. The Windows (CP9)", "pos": Vector3(-278.8, -40.25, 2278.1), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_dive", "label": "Level 7: 11. The Dive (CP10)", "pos": Vector3(-298.8, -94.25, 1944.1), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_belts", "label": "Level 7: 12. The Belts (CP11)", "pos": Vector3(-504.5, -151.25, 1906.1), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_presses", "label": "Level 7: 13. The Presses (CP12)", "pos": Vector3(-341.5, -154.25, 1763.1), "yaw": -90.0, "course": false, "cid": 0},
	{"id": "l7_hall", "label": "Level 7: 14. Corridor 9 (CP13)", "pos": Vector3(-190.5, -160.25, 1745.1), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_bells", "label": "Level 7: 15. The Bell Tower (CP14)", "pos": Vector3(-190.5, -160.25, 1637.5), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_rocket", "label": "Level 7: 16. The Rocket Shaft (CP15)", "pos": Vector3(-190.5, -141.05, 1566.1), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_climb", "label": "Level 7: 17. The Rocket Climb (CP16)", "pos": Vector3(-211.5, -172.05, 1105.1), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_hoist", "label": "Level 7: 18. The Hoist (CP17)", "pos": Vector3(-655.2, -108.05, 1065.1), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_gate", "label": "Level 7: 19. The Timed Gate (CP18)", "pos": Vector3(-917.2, -101.15, 755.7), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_glide", "label": "Level 7: 20. The Long Drop (CP19)", "pos": Vector3(-1023.2, -105.15, 736.7), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_crypt", "label": "Level 7: 21. The Crypt (CP20)", "pos": Vector3(-1350.8, -178.15, 579.0), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_bones", "label": "Level 7: 22. The Catacombs (CP21)", "pos": Vector3(-1433.2, -185.35, 579.0), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l7_hands", "label": "Level 7: 23. The Hands (CP22)", "pos": Vector3(-1642.2, -205.95, 562.4), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_empty", "label": "Level 7: 24. The Empty Hall (CP23)", "pos": Vector3(-1642.2, -214.85, -15.4), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_boss", "label": "Level 7: 25. The Knot (CP24)", "pos": Vector3(-1642.2, -217.85, -74.4), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l7_end", "label": "Level 7: 26. The Last Lift (CP25)", "pos": Vector3(-1642.2, -217.85, -154.6), "yaw": 0.0, "course": false, "cid": 0},
]
const LEVEL_6_LOCATIONS: Array[Dictionary] = [
	{"id": "l5_lift", "label": "Level 5: 1. The Lift", "pos": Vector3(0.0, 0.05, 2698.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_hook", "label": "Level 5: 2. The Hook (CP1)", "pos": Vector3(0.0, 0.05, 2576.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_estate", "label": "Level 5: 3. The Estate (CP2)", "pos": Vector3(0.0, -129.95, 1758.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_street", "label": "Level 5: 4. The Street (CP3)", "pos": Vector3(4.0, -157.95, 1612.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_bounce", "label": "Level 5: 5. The Bounce (CP4)", "pos": Vector3(0.0, -194.95, 1182.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_roof", "label": "Level 5: 6. The Roof (CP5)", "pos": Vector3(108.0, -209.95, 956.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_harbour", "label": "Level 5: 7. The Rocket (CP6)", "pos": Vector3(158.0, -241.95, 780.0), "yaw": 90.0, "course": false, "cid": 0},
	{"id": "l5_stomach", "label": "Level 5: 8. The Stomach (CP7)", "pos": Vector3(0.0, -181.08, 619.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_gut", "label": "Level 5: 9. The Gut (CP8)", "pos": Vector3(0.0, -184.08, 472.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_heart", "label": "Level 5: 10. The Heart (CP9)", "pos": Vector3(0.0, -236.08, 84.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_nerve", "label": "Level 5: 11. The Nerve (CP10)", "pos": Vector3(0.0, -247.08, -69.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_knot", "label": "Level 5: 12. The Nerves (CP11)", "pos": Vector3(0.0, -247.08, -304.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "l5_brain", "label": "Level 5: 13. The Brain", "pos": Vector3(0.0, -247.08, -430.0), "yaw": 0.0, "course": false, "cid": 0},
]

const TUTORIAL_LOCATIONS: Array[Dictionary] = [
	{"id": "tut_street", "label": "Tutorial: 1. The Galleries", "pos": Vector3(0.0, 10.1, -174.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_arch", "label": "Tutorial: 2. The Archway", "pos": Vector3(0.0, 10.1, -238.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_canyon", "label": "Tutorial: 3. The Courtyard Gap (CP1)", "pos": Vector3(0.0, -0.9, -329.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_zigzag", "label": "Tutorial: 4. Wall Zigzag", "pos": Vector3(0.0, -0.9, -380.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_drop", "label": "Tutorial: 5. The Spillway (CP2)", "pos": Vector3(0.0, 0.1, -477.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_arena1", "label": "Tutorial: Arena 1: Courtyard (Kick / SMG)", "pos": Vector3(0.0, -33.9, -589.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_zip1", "label": "Tutorial: Pull Grapple 1: Anchor (CP4)", "pos": Vector3(0.0, -33.9, -675.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_zip2", "label": "Tutorial: Pull Grapple 2: Giant Wall (CP5)", "pos": Vector3(0.0, -23.9, -771.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_lifts", "label": "Tutorial: Double Zip: The Lift Shafts (CP6)", "pos": Vector3(-4.0, -30.9, -918.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_rail", "label": "Tutorial: Rail Shootout (CP7)", "pos": Vector3(5.0, -30.9, -1083.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_arena2", "label": "Tutorial: Arena 2: Boiler Hall (Shotgun)", "pos": Vector3(0.0, -42.9, -1318.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_shaft", "label": "Tutorial: Great Stomp 1: The Stairwell (CP9)", "pos": Vector3(0.0, -42.9, -1431.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_dive", "label": "Tutorial: Great Stomp 2: The Dive (CP10)", "pos": Vector3(0.0, -18.9, -1487.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_flue", "label": "Tutorial: Stomp + Zip: The Flue (CP11)", "pos": Vector3(0.0, -34.4, -1549.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_alley", "label": "Tutorial: The Garden Alley", "pos": Vector3(0.0, -34.4, -1700.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_arena3", "label": "Tutorial: Arena 3: Post Hall (Two Guns)", "pos": Vector3(0.0, -39.9, -1843.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_conjure", "label": "Tutorial: Concrete Conjure (CP13)", "pos": Vector3(0.0, -39.9, -1949.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_step", "label": "Tutorial: Conjure + Stomp: The Step (CP14)", "pos": Vector3(0.0, -40.9, -2075.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_climb", "label": "Tutorial: Stomp + Conjure + Stomp: The Dam (CP15)", "pos": Vector3(0.0, -33.9, -2143.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_switch", "label": "Tutorial: Rail Switch (CP16)", "pos": Vector3(0.0, -15.9, -2213.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_arena4", "label": "Tutorial: Arena 4: Cistern (Two Guns)", "pos": Vector3(0.0, -29.9, -2383.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_triple", "label": "Tutorial: Zip + Conjure + Stomp (CP18)", "pos": Vector3(0.0, -29.9, -2485.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_exam2", "label": "Tutorial: The Tower: Zip to the Wall (CP19)", "pos": Vector3(0.0, -9.9, -2617.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_exam3", "label": "Tutorial: Conjure and Slide (CP20)", "pos": Vector3(4.0, -16.9, -2785.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_arena5", "label": "Tutorial: Arena 5: Forum (Three Guns)", "pos": Vector3(0.0, -40.9, -2906.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_escape", "label": "Tutorial: Final Escape Pipe", "pos": Vector3(0.0, -40.9, -3007.0), "yaw": 0.0, "course": false, "cid": 0},
	{"id": "tut_end", "label": "Tutorial: Ending Cutscene", "pos": Vector3(0.0, -47.7, -3105.0), "yaw": 0.0, "course": false, "cid": 0},
]

const PERK_ENTRIES: Array[Dictionary] = [
	{"id": "pull_grapple", "type": 0, "label": "Pull Grapple / Vortex SMG", "desc": "[SHIFT] Zip-Pull | [LMB] 36-rd Auto SMG (3 reloads, ↑↓↑)"},
	{"id": "glide", "type": 1, "label": "Glide / Redline Revolver", "desc": "[SHIFT] Hold to Glide, Look Down for Speed, Look Up for Height  |  [LMB] Redline Revolver"},
	{"id": "great_stomp", "type": 2, "label": "Great Stomp / Kinetic Shotgun", "desc": "[SHIFT] Launch Up, Dive in the Air, Let Go Low to Swoop | [LMB] 2-rd Pump Shotgun (3 reloads, ↓↑)"},
	{"id": "jump_mine", "type": 3, "label": "Jump Mine / Return Saw", "desc": "[SHIFT] Throw a Mine (3x), Fly Through It for Speed and Height, Works in Mid-Air | [LMB] Blade That Flies Back (5 throws)"},
	{"id": "wrecking_ball", "type": 4, "label": "Wrecking Ball / Harpoon", "desc": "[SHIFT] Ram Walls and Robots, Each Wall Adds Time | [LMB] Harpoon, Drag, Hurl (1 reload, ↓→↑)"},
	{"id": "blink_orb", "type": 5, "label": "Blink Orb / Grav-Orb Launcher", "desc": "[SHIFT] Hold: Send an Orb, Let Go: Be Where It Is, Goes Through Grilles | [LMB] 1-Shot Gathering Vortex Orb (250 AoE)"},
	{"id": "rewind", "type": 6, "label": "Rewind / Nail Gun", "desc": "[SHIFT] Hold: Rewind Yourself and Your Health, Let Go: Move Again | [LMB] 6 Homing Nails (2 reloads, ←→)"},
	{"id": "encore", "type": 7, "label": "Encore / Rocket Launcher", "desc": "[SHIFT] Press Twice on the Beat, Every Gun You Hold Gets Its Own Trick | [LMB] 1 Rocket (265 AoE)"},
	{"id": "concrete_conjure", "type": 8, "label": "Conjure / Railgun Sniper", "desc": "[SHIFT] Switch Ground and Wall, [LMB] Place It | [LMB] 200 DMG Piercing Rail (3 reloads, ↓←↑)"},
]

const UNLOCK_ENTRIES: Array[Dictionary] = [
	{"id": "grapple", "label": "Infinite Tether Grapple [RMB]"},
	{"id": "double_jump", "label": "Rechargeable Double Jump [SPACE]"},
]

const ENEMY_ENTRIES: Array[Dictionary] = [
	{"id": "wraith", "type": 0, "label": "Soldier", "color": Color(0.66, 0.60, 0.38)},
	{"id": "laser", "type": 1, "label": "Searchlight (Laser)", "color": Color(0.86, 0.68, 0.34)},
	{"id": "hive", "type": 2, "label": "Boiler (Launches Sputniks)", "color": Color(0.44, 0.58, 0.44)},
	{"id": "bomb", "type": 3, "label": "Floating Bomb", "color": Color(0.70, 0.32, 0.24)},
	{"id": "pylon", "type": 4, "label": "Transformer (Shields Others)", "color": Color(0.44, 0.56, 0.62)},
	{"id": "stalker", "type": 5, "label": "Rover (Charges)", "color": Color(0.60, 0.60, 0.44)},
	{"id": "mite", "type": 6, "label": "Sputnik (Chaser)", "color": Color(0.74, 0.72, 0.66)},
	{"id": "orb", "type": 7, "label": "Drone", "color": Color(0.56, 0.60, 0.40)},
	{"id": "skull", "type": 8, "label": "Loudspeaker", "color": Color(0.60, 0.58, 0.54)},
	{"id": "icon", "type": 9, "label": "Icon (Moves When Unseen)", "color": Color(0.78, 0.60, 0.30)},
	{"id": "censer", "type": 10, "label": "Censer (Burning Incense)", "color": Color(0.82, 0.48, 0.24)},
	{"id": "seraph", "type": 11, "label": "Seraph (Low And High Beams)", "color": Color(0.80, 0.70, 0.48)},
	{"id": "mimic", "type": 12, "label": "Mimic (Hides As A Prop)", "color": Color(0.78, 0.74, 0.66)},
	{"id": "wreck", "type": 13, "label": "Wreck (Car Bug, Rams And Harpoons)", "color": Color(0.46, 0.57, 0.60)},
	{"id": "launcher", "type": 14, "label": "Katyusha (Rocket Bug)", "color": Color(0.48, 0.52, 0.32)},
]


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
	var world := get_tree().root.find_child("BrutalistWorld", true, false)
	if world != null:
		var mm: Variant = world.get("map_mode")
		if mm is String:
			_map_mode = String(mm)
	_build_ui()
	_panel.visible = false
	_log_line("[color=#3cd8ff]BRUTAL VELOCITY DEV CONSOLE[/color]  —  Type [color=#ffd152]tp[/color], [color=#ffd152]give[/color], [color=#ffd152]spawn[/color], [color=#ffd152]god[/color], [color=#ffd152]noclip[/color], [color=#ffd152]ui[/color], [color=#ffd152]unlock[/color], or [color=#ffd152]help[/color].")


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.04
	_panel.anchor_right = 0.96
	_panel.anchor_top = 0.03
	_panel.anchor_bottom = 0.80
	_panel.offset_left = 0.0
	_panel.offset_right = 0.0
	_panel.offset_top = 0.0
	_panel.offset_bottom = 0.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.07, 0.95)
	style.border_color = Color(0.72, 0.68, 0.58, 0.80)
	style.set_border_width_all(2)
	style.set_content_margin_all(12)
	style.anti_aliasing = false
	_panel.add_theme_stylebox_override(&"panel", style)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 8)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "DEV CONSOLE  [` / ~ / ESC to close]"
	title.clip_text = true
	title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	title.add_theme_color_override(&"font_color", RationCard.PAPER)
	vbox.add_child(title)

	var top_bar := HFlowContainer.new()
	top_bar.add_theme_constant_override(&"h_separation", 8)
	top_bar.add_theme_constant_override(&"v_separation", 6)
	vbox.add_child(top_bar)

	for btn_def in [
		["TP List", "tp"],
		["Give Perks", "give"],
		["Spawn Enemy", "spawn"],
		["God", "god"],
		["Noclip", "noclip"],
		["UI Mode", "ui"],
		["Unlocks", "unlocks"],
		["Clear Perks", "clear_perks"],
		["Clear Times", "clear_times"],
		["Help", "help"],
		["Clear Log", "clear"],
	]:
		var qb := Button.new()
		qb.text = btn_def[0]
		var cmd_str: String = btn_def[1]
		RationCard.style_ticket(qb, 11)
		qb.pressed.connect(_on_quick_command.bind(cmd_str))
		top_bar.add_child(qb)

	_output = RichTextLabel.new()
	_output.bbcode_enabled = true
	_output.scroll_following = true
	_output.selection_enabled = true
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_output.size_flags_stretch_ratio = 1.0
	_output.custom_minimum_size = Vector2(0.0, 90.0)
	vbox.add_child(_output)

	_chip_note = Label.new()
	_chip_note.clip_text = true
	_chip_note.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_chip_note.add_theme_color_override(&"font_color", RationCard.PAPER)
	_chip_note.add_theme_font_size_override(&"font_size", 12)
	vbox.add_child(_chip_note)

	_chip_scroll = ScrollContainer.new()
	_chip_scroll.custom_minimum_size = Vector2(0.0, 90.0)
	_chip_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chip_scroll.size_flags_stretch_ratio = 1.5
	_chip_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_chip_scroll)

	_chip_flow = HFlowContainer.new()
	_chip_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chip_flow.add_theme_constant_override(&"h_separation", 6)
	_chip_flow.add_theme_constant_override(&"v_separation", 6)
	_chip_scroll.add_child(_chip_flow)

	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override(&"separation", 8)
	vbox.add_child(input_row)

	var prompt := Label.new()
	prompt.text = ">"
	prompt.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.32))
	input_row.add_child(prompt)

	_cmd_input = LineEdit.new()
	_cmd_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cmd_input.placeholder_text = "Type 'tp <loc>', 'give <perk>', 'spawn <enemy>', 'god', 'noclip', or 'help'..."
	_cmd_input.text_submitted.connect(_on_command_submitted)
	_cmd_input.text_changed.connect(_on_input_changed)
	_cmd_input.gui_input.connect(_on_input_gui_input)
	input_row.add_child(_cmd_input)

	var run_btn := Button.new()
	run_btn.text = "RUN"
	RationCard.style_ticket(run_btn, 14, RationCard.GREEN)
	run_btn.pressed.connect(func() -> void: _on_command_submitted(_cmd_input.text))
	input_row.add_child(run_btn)

	_refresh_chips("")


func _input(event: InputEvent) -> void:
	var is_tilde := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_QUOTELEFT or ke.keycode == KEY_QUOTELEFT or ke.unicode == 96 or ke.unicode == 126:
				is_tilde = true
			elif _is_open and ke.keycode == KEY_ESCAPE:
				_set_open(false)
				get_viewport().set_input_as_handled()
				return
	if is_tilde and not _is_pause_menu_open():
		_set_open(not _is_open)
		get_viewport().set_input_as_handled()


func _is_pause_menu_open() -> bool:
	var menu := get_tree().get_first_node_in_group(&"pause_menu") as PauseMenu
	return menu != null and menu.is_paused()


func _set_open(open_state: bool) -> void:
	_is_open = open_state
	_panel.visible = _is_open
	layer = PauseMenu.LAYER_ON_TOP if _is_open else 10
	if _player != null:
		_player.console_open = _is_open
	if _is_open:
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_cmd_input.text = ""
		_cmd_input.grab_focus()
		_refresh_chips("")
	else:
		_cmd_input.release_focus()
		var director := get_tree().get_first_node_in_group(&"tutorial_director") as TutorialDirector
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if director != null and director.is_finish_shown() else Input.MOUSE_MODE_CAPTURED
		if _player != null:
			_player.notify_mouse_recaptured()
	get_tree().call_group(&"tutorial_director", &"set_texts_hidden", _is_open)


func _on_quick_command(cmd: String) -> void:
	_execute_command(cmd)
	_cmd_input.grab_focus()


func _on_input_gui_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed:
		return
	if ke.keycode == KEY_UP:
		if not _history.is_empty():
			_history_idx = maxi(0, _history_idx - 1) if _history_idx > 0 else (_history.size() - 1)
			_cmd_input.text = _history[_history_idx]
			_cmd_input.caret_column = _cmd_input.text.length()
			_refresh_chips(_cmd_input.text)
		get_viewport().set_input_as_handled()
	elif ke.keycode == KEY_DOWN:
		if not _history.is_empty() and _history_idx >= 0:
			_history_idx += 1
			if _history_idx >= _history.size():
				_history_idx = -1
				_cmd_input.text = ""
			else:
				_cmd_input.text = _history[_history_idx]
				_cmd_input.caret_column = _cmd_input.text.length()
			_refresh_chips(_cmd_input.text)
		get_viewport().set_input_as_handled()
	elif ke.keycode == KEY_TAB:
		_try_autocomplete()
		get_viewport().set_input_as_handled()


func _on_input_changed(new_text: String) -> void:
	var cleaned := new_text.replace("`", "").replace("~", "")
	if cleaned != new_text:
		_cmd_input.text = cleaned
		_cmd_input.caret_column = cleaned.length()
	_refresh_chips(cleaned)


func _get_available_locations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var director := get_tree().get_first_node_in_group(&"tutorial_director") as TutorialDirector if get_tree() != null else null
	if director != null:
		var is_speedrun := GameSettings.is_story_speedrun(director.get_level_id())
		var places := TUTORIAL_LOCATIONS
		if director.get_level_id() == "level2":
			places = LEVEL_2_LOCATIONS
		elif director.get_level_id() == "level3":
			places = LEVEL_3_LOCATIONS
		elif director.get_level_id() == "level6":
			places = LEVEL_6_LOCATIONS
		elif director.get_level_id() == "level7":
			places = LEVEL_7_LOCATIONS
		elif director.get_level_id() == "level8":
			places = LEVEL_8_LOCATIONS
		elif director.get_level_id() == "level9":
			places = LEVEL_9_LOCATIONS
		elif director.get_level_id() == "level10":
			places = LEVEL_10_LOCATIONS
		elif director.get_level_id() == "level11":
			places = LEVEL_11_LOCATIONS
		elif director.get_level_id() == "level12":
			places = LEVEL_12_LOCATIONS
		elif director is LevelWipDirector:
			places = WIP_LOCATIONS
		for tloc in places:
			if is_speedrun and tloc["id"] in ["l5_hook", "l8_hall", "l9_boots"]:
				continue
			if is_speedrun and tloc["id"] in ["l1_hall", "l2_lift", "wip_start", "l5_lift", "l6_lift", "l7_lift", "l8_lift", "l9_door", "l10_dock", "l11_bridge"]:
				var room := tloc.duplicate()
				room["label"] = String(tloc["label"]).get_slice(":", 0) + ": 1. Speedrun Start"
				room["pos"] = director._get_speedrun_spawn()
				result.append(room)
				continue
			result.append(tloc)
		return result
	for loc in LOCATIONS:
		if _map_mode == "all":
			result.append(loc)
		elif _map_mode == "sandbox":
			if not bool(loc["course"]):
				result.append(loc)
	return result


func _try_autocomplete() -> void:
	var raw := _cmd_input.text.strip_edges().to_lower()
	if raw.begins_with("tp "):
		var q := raw.substr(3).strip_edges()
		for loc in _get_available_locations():
			var lid: String = str(loc["id"])
			if q.is_empty() or lid.begins_with(q) or lid.contains(q):
				_cmd_input.text = "tp " + lid
				_cmd_input.caret_column = _cmd_input.text.length()
				return
	elif raw.begins_with("give "):
		var q := raw.substr(5).strip_edges()
		for pe in PERK_ENTRIES:
			var pid: String = str(pe["id"])
			if q.is_empty() or pid.begins_with(q) or pid.contains(q):
				_cmd_input.text = "give " + pid
				_cmd_input.caret_column = _cmd_input.text.length()
				return
	elif raw.begins_with("spawn "):
		var q := raw.substr(6).strip_edges()
		for ee in ENEMY_ENTRIES:
			var eid: String = str(ee["id"])
			if q.is_empty() or eid.begins_with(q) or eid.contains(q):
				_cmd_input.text = "spawn " + eid
				_cmd_input.caret_column = _cmd_input.text.length()
				return
	elif raw.begins_with("god ") or raw.begins_with("noclip "):
		var verb := "god " if raw.begins_with("god ") else "noclip "
		var q := raw.substr(verb.length()).strip_edges()
		for opt: String in ["on", "off"]:
			if q.is_empty() or opt.begins_with(q):
				_cmd_input.text = verb + opt
				_cmd_input.caret_column = _cmd_input.text.length()
				return
	elif raw.begins_with("ui "):
		var q := raw.substr(3).strip_edges()
		for opt: String in ["minimal", "classic", "toggle"]:
			if q.is_empty() or opt.begins_with(q):
				_cmd_input.text = "ui " + opt
				_cmd_input.caret_column = _cmd_input.text.length()
				return
	elif raw.begins_with("clear_times "):
		var q := raw.substr(12).strip_edges()
		for opt: String in ["tutorial", "level1", "level2", "wip1", "wip2", "level5", "level6", "level7", "level8", "all"]:
			if q.is_empty() or opt.begins_with(q):
				_cmd_input.text = "clear_times " + opt
				_cmd_input.caret_column = _cmd_input.text.length()
				return
	elif raw.begins_with("unlock ") or raw.begins_with("lock "):
		var verb := "unlock " if raw.begins_with("unlock ") else "lock "
		var q := raw.substr(verb.length()).strip_edges()
		for ue in UNLOCK_ENTRIES:
			var uid: String = str(ue["id"])
			if q.is_empty() or uid.begins_with(q) or uid.contains(q):
				_cmd_input.text = verb + uid
				_cmd_input.caret_column = _cmd_input.text.length()
				return


func _refresh_chips(text: String) -> void:
	for child in _chip_flow.get_children():
		_chip_flow.remove_child(child)
		child.queue_free()
	_chip_scroll.scroll_vertical = 0
	_chip_note.text = ""

	var lower := text.strip_edges().to_lower()
	if lower.begins_with("spawn"):
		var q := lower.substr(5).strip_edges()
		for i in range(ENEMY_ENTRIES.size()):
			var ee := ENEMY_ENTRIES[i]
			var eid: String = str(ee["id"])
			var elbl: String = str(ee["label"])
			if q.is_empty() or eid.contains(q) or elbl.to_lower().contains(q) or str(i + 1) == q:
				_add_chip("%d. %s" % [i + 1, elbl], "spawn " + eid, ee["color"])
		_add_chip("RANDOM ENEMY", "spawn random", Color(0.95, 0.90, 0.80))
		return

	if lower.begins_with("god") or lower.begins_with("noclip"):
		var g_on := _player.god_mode if _player != null else false
		var nc_on := _player.noclip_mode if _player != null else false
		_add_chip("GOD MODE: " + ("ON" if g_on else "OFF"), "god", Color(0.24, 1.0, 0.65) if g_on else Color(1.0, 0.82, 0.32))
		_add_chip("NOCLIP: " + ("ON" if nc_on else "OFF"), "noclip", Color(0.24, 0.94, 1.0) if nc_on else Color(1.0, 0.82, 0.32))
		return

	if lower.begins_with("clear_times") or lower.begins_with("clear_records"):
		_add_chip("CLEAR ALL TIMES & GHOSTS", "clear_times all", Color(1.0, 0.26, 0.22))
		return

	if lower.begins_with("ui"):
		var is_min := KineticHUD.instance.minimal_ui if (KineticHUD.instance != null and is_instance_valid(KineticHUD.instance)) else true
		_add_chip("MINIMAL UI" + (" [ACTIVE]" if is_min else ""), "ui minimal", Color(0.86, 0.87, 0.84))
		_add_chip("CLASSIC UI" + (" [ACTIVE]" if not is_min else ""), "ui classic", Color(0.24, 0.88, 1.0))
		_add_chip("TOGGLE UI", "ui toggle", Color(1.0, 0.82, 0.32))
		return

	if lower.begins_with("unlock") or lower.begins_with("lock"):
		var g_on := GameSettings.owns_upgrade(GameSettings.UPGRADE_GRAPPLE)
		var dj_on := GameSettings.owns_upgrade(GameSettings.UPGRADE_DOUBLE_JUMP)
		var sp_on := GameSettings.owns_upgrade(GameSettings.UPGRADE_SPIKES)
		_add_chip("UNLOCK GRAPPLE" + (" [ON]" if g_on else ""), "unlock grapple", Color(0.24, 1.0, 0.65))
		_add_chip("LOCK GRAPPLE" + (" [OFF]" if not g_on else ""), "lock grapple", Color(1.0, 0.36, 0.28))
		_add_chip("UNLOCK DOUBLE JUMP" + (" [ON]" if dj_on else ""), "unlock double_jump", Color(0.24, 0.94, 1.0))
		_add_chip("LOCK DOUBLE JUMP" + (" [OFF]" if not dj_on else ""), "lock double_jump", Color(1.0, 0.36, 0.28))
		_add_chip("UNLOCK SPIKED BOOTS" + (" [ON]" if sp_on else ""), "unlock spikes", Color(0.42, 0.90, 0.84))
		_add_chip("LOCK SPIKED BOOTS" + (" [OFF]" if not sp_on else ""), "lock spikes", Color(1.0, 0.36, 0.28))
		_add_chip("UNLOCK ALL", "unlock all", Color(1.0, 0.84, 0.28))
		_add_chip("LOCK ALL", "lock all", Color(1.0, 0.44, 0.36))
		return

	if lower.begins_with("give"):
		var q := lower.substr(4).strip_edges()
		for i in range(PERK_ENTRIES.size()):
			var pe := PERK_ENTRIES[i]
			var pid: String = str(pe["id"])
			var plbl: String = str(pe["label"])
			if q.is_empty() or pid.contains(q) or plbl.to_lower().contains(q) or str(i + 1) == q:
				_add_chip("%d. %s" % [i + 1, plbl], "give " + pid, PlayerController.get_perk_color(int(pe["type"])))
		_add_chip("ALL PERKS", "give all", Color(0.92, 0.94, 0.98))
		return

	var filter_tp := ""
	if lower.begins_with("tp"):
		filter_tp = lower.substr(2).strip_edges()
	elif not lower.is_empty() and not lower.begins_with("help") and not lower.begins_with("clear"):
		filter_tp = lower

	var avail_locs := _get_available_locations()
	_chip_note.text = "TELEPORT TO"
	for i in range(avail_locs.size()):
		var loc := avail_locs[i]
		var lid: String = str(loc["id"])
		var lbl: String = str(loc["label"])
		if filter_tp.is_empty() or lid.contains(filter_tp) or lbl.to_lower().contains(filter_tp) or str(i + 1) == filter_tp:
			var cid: int = int(loc.get("cid", 1))
			var col := Color(0.24, 0.88, 1.0)
			if bool(loc["course"]):
				if cid == 3:
					col = Color(1.0, 0.32, 0.30)
				elif cid == 2:
					col = Color(0.86, 0.42, 1.0)
				else:
					col = Color(1.0, 0.80, 0.30)
			_add_chip(_get_place_name(i, lbl), "tp " + lid, col)


func _get_place_name(i: int, label: String) -> String:
	var place := label.get_slice(": ", label.get_slice_count(": ") - 1).get_slice(" (CP", 0)
	var dot := place.find(". ")
	if dot > 0 and place.left(dot).is_valid_int():
		place = place.substr(dot + 2)
	return "%d. %s" % [i + 1, place]


func _add_chip(caption: String, cmd: String, accent: Color) -> void:
	var btn := Button.new()
	btn.text = caption
	RationCard.style_ticket(btn, 11, _get_ink(accent))
	btn.pressed.connect(func() -> void:
		_execute_command(cmd)
		if cmd.begins_with("tp ") or cmd.begins_with("spawn "):
			_set_open(false)
		else:
			_cmd_input.grab_focus()
	)
	_chip_flow.add_child(btn)


func _get_ink(accent: Color) -> Color:
	var best := RationCard.INK
	var gap := 9.0
	for ink: Color in [RationCard.RED, RationCard.GREEN, RationCard.BLUE, RationCard.OCHRE]:
		var off := absf(wrapf(ink.h - accent.h, -0.5, 0.5))
		if off < gap:
			gap = off
			best = ink
	return best if accent.s > 0.15 else RationCard.INK


func _on_command_submitted(raw_text: String) -> void:
	var trimmed := raw_text.strip_edges()
	_cmd_input.text = ""
	if trimmed.is_empty():
		return
	if _history.is_empty() or _history[_history.size() - 1] != trimmed:
		_history.append(trimmed)
	_history_idx = -1
	_execute_command(trimmed)
	_refresh_chips("")


func _execute_command(raw_cmd: String) -> void:
	var trimmed := raw_cmd.strip_edges()
	_log_line("[color=#8fa0b5]> " + trimmed + "[/color]")
	var parts := trimmed.split(" ", false)
	if parts.is_empty():
		return
	var cmd := parts[0].to_lower()
	var arg := parts[1].to_lower() if parts.size() >= 2 else ""
	var arg2 := parts[2].to_lower() if parts.size() >= 3 else ""

	match cmd:
		"help":
			_log_line("[color=#3cd8ff]Commands:[/color]")
			_log_line("  [color=#ffd152]tp[/color] — show all Sandbox & Course teleport locations (clickable buttons below)")
			_log_line("  [color=#ffd152]tp <name|number>[/color] — teleport to a segment (e.g. [color=#c8d2dc]tp c3_arena1[/color] or [color=#c8d2dc]tp 17[/color])")
			_log_line("  [color=#ffd152]give[/color] — show all perks (clickable buttons below)")
			_log_line("  [color=#ffd152]give <perk|number|all>[/color] — give perk (e.g. [color=#c8d2dc]give glide[/color], [color=#c8d2dc]give 4[/color], [color=#c8d2dc]give all[/color])")
			_log_line("  [color=#ffd152]spawn[/color] — show all enemies (clickable buttons below)")
			_log_line("  [color=#ffd152]spawn <enemy|number|random> [count][/color] — spawn enemy in front of you (e.g. [color=#c8d2dc]spawn rusher[/color], [color=#c8d2dc]spawn 1 3[/color])")
			_log_line("  [color=#ffd152]god [on|off][/color] — toggle invulnerability (god-mode)")
			_log_line("  [color=#ffd152]noclip [on|off][/color] — toggle free-flight through walls ([SPACE] up, [CTRL] down, [SHIFT] fast)")
			_log_line("  [color=#ffd152]unlocks[/color] — show permanent unlock status (grapple, double_jump, spikes)")
			_log_line("  [color=#ffd152]unlock <grapple|double_jump|spikes|all>[/color]  |  [color=#ffd152]lock <grapple|double_jump|spikes|all>[/color] — permanently unlock or lock core abilities")
			_log_line("  [color=#ffd152]ui <minimal|classic|toggle>[/color] — switch between brutalist minimal HUD and classic HUD")
			_log_line("  [color=#ffd152]clear_times [tutorial|level1|level2|wip1|wip2|level5|level6|level7|level8|level9|level10|level11|all][/color] — clear saved best course times and ghost players")
			_log_line("  [color=#ffd152]clear_perks[/color] — clear held perks   |   [color=#ffd152]clear[/color] — clear console log")
		"clear":
			_output.clear()
		"clear_times", "clear_records", "reset_times":
			_handle_clear_times(arg)
		"clear_perks":
			if _player != null:
				_player.clear_perks()
				_log_line("[color=#ffd152]Cleared all held perks.[/color]")
		"tp":
			_handle_tp(arg)
		"give":
			_handle_give(arg)
		"spawn":
			if _handle_spawn(arg, arg2):
				_set_open(false)
		"god", "godmode", "god_mode":
			_handle_god(arg)
		"noclip", "nc", "fly":
			_handle_noclip(arg)
		"ui":
			_handle_ui_mode(arg)
		"unlocks":
			_handle_unlock_status()
		"unlock":
			_handle_unlock_toggle(arg, true)
		"lock":
			_handle_unlock_toggle(arg, false)
		_:
			_log_line("[color=#ff5a36]Unknown command:[/color] '%s'. Type [color=#ffd152]help[/color]." % cmd)


func _handle_clear_times(arg: String) -> void:
	if arg == "level1":
		arg = "level2"
	elif arg == "level2":
		arg = "level3"
	elif arg == "wip1":
		arg = "level4"
	elif arg == "wip2":
		arg = "level5"
	elif arg == "level5":
		arg = "level6"
	elif arg == "level6":
		arg = "level7"
	elif arg == "level7":
		arg = "level8"
	elif arg == "level8":
		arg = "level9"
	elif arg == "level9":
		arg = "level10"
	elif arg == "level10":
		arg = "level11"
	elif arg == "level11":
		arg = "level12"
	if arg.is_empty():
		_log_line("[color=#3cd8ff]Best Course Times & Ghosts:[/color]")
		for map_id: String in GameSettings.STORY_LEVELS:
			_log_line("  %s speedrun: [color=#ffd152]%s[/color]" % [String(GameSettings.get_map_info(map_id)["name"]).capitalize(), GameSettings.format_time(GameSettings.get_best_time(GameSettings.get_speedrun_record_id(map_id)))])
		_log_line("  Use [color=#ffd152]clear_times tutorial|level1|level2|wip1|wip2|level5|level6|level7|level8|level9|level10|level11|all[/color] or click a button below.")
		_refresh_chips("clear_times")
		return
	if arg == "all":
		GameSettings.clear_all_course_records()
		_log_line("[color=#66ff99]Cleared all best course times and ghost players.[/color]")
		_refresh_chips("clear_times")
		return
	if GameSettings.is_story_level(arg):
		GameSettings.clear_story_records(arg)
		_log_line("[color=#66ff99]Cleared %s times and ghost player.[/color]" % String(GameSettings.get_map_info(arg)["name"]).capitalize())
		_refresh_chips("clear_times")
		return
	_log_line("[color=#ff5a36]Invalid target:[/color] '%s'. Use [color=#ffd152]clear_times tutorial[/color], [color=#ffd152]level1[/color], [color=#ffd152]level2[/color] or [color=#ffd152]all[/color]." % arg)


func _handle_ui_mode(arg: String) -> void:
	var hud := KineticHUD.instance
	if hud == null or not is_instance_valid(hud):
		hud = get_tree().root.find_child("KineticHUD", true, false) as KineticHUD
	if hud == null:
		_log_line("[color=#ff5a36]HUD not found.[/color]")
		return
	if arg.is_empty() or arg == "status":
		var mode_str := "[color=#d8dad6]MINIMAL[/color]" if hud.minimal_ui else "[color=#3cd8ff]CLASSIC[/color]"
		_log_line("[color=#3cd8ff]Current UI mode:[/color] " + mode_str + "  —  Use [color=#ffd152]ui minimal[/color], [color=#ffd152]ui classic[/color], or [color=#ffd152]ui toggle[/color].")
		_refresh_chips("ui")
		return
	if arg == "minimal" or arg == "new" or arg == "brutal" or arg == "default":
		hud.set_ui_mode(true)
		_log_line("[color=#66ff99]Switched UI mode to[/color] [color=#d8dad6]MINIMAL[/color].")
	elif arg == "classic" or arg == "old" or arg == "legacy" or arg == "revert":
		hud.set_ui_mode(false)
		_log_line("[color=#66ff99]Reverted UI mode to[/color] [color=#3cd8ff]CLASSIC[/color].")
	elif arg == "toggle":
		hud.set_ui_mode(not hud.minimal_ui)
		_log_line("[color=#66ff99]Switched UI mode to[/color] " + ("[color=#d8dad6]MINIMAL[/color]." if hud.minimal_ui else "[color=#3cd8ff]CLASSIC[/color]."))
	else:
		_log_line("[color=#ff5a36]Unknown UI mode:[/color] '%s'. Use [color=#ffd152]minimal[/color], [color=#ffd152]classic[/color], or [color=#ffd152]toggle[/color]." % arg)
		return
	_refresh_chips("ui")


func _get_upgrade_status(id: String, usable: bool) -> String:
	if usable:
		return "[color=#66ff99]UNLOCKED[/color]"
	if GameSettings.owns_upgrade(id):
		return "[color=#ffd152]UNLOCKED, BUT OFF IN THIS LEVEL (LEVEL UPGRADES ONLY)[/color]"
	return "[color=#ff5a36]LOCKED[/color]"


func _handle_unlock_status() -> void:
	if _player == null:
		_log_line("[color=#ff5a36]Player not found.[/color]")
		return
	var g_str := _get_upgrade_status(GameSettings.UPGRADE_GRAPPLE, _player.grapple_unlocked)
	var dj_str := _get_upgrade_status(GameSettings.UPGRADE_DOUBLE_JUMP, _player.double_jump_unlocked)
	_log_line("[color=#3cd8ff]Permanent Unlocks (saved across sessions):[/color]")
	_log_line("  1. [color=#ffd152]grapple[/color]      — Infinite Tether Grapple [RMB]:  " + g_str)
	_log_line("  2. [color=#ffd152]double_jump[/color]  — Rechargeable Double Jump [SPACE]:  " + dj_str)
	_log_line("  3. [color=#ffd152]spikes[/color]       — Spiked Boots, walk on climbing mesh:  " + _get_upgrade_status(GameSettings.UPGRADE_SPIKES, _player.spikes_unlocked))
	_log_line("  Use [color=#ffd152]unlock <grapple|double_jump|spikes|all>[/color] or [color=#ffd152]lock <grapple|double_jump|spikes|all>[/color].")
	_refresh_chips("unlocks")


func _handle_unlock_toggle(arg: String, state: bool) -> void:
	if arg.is_empty() or arg == "list":
		_handle_unlock_status()
		return
	if _player == null:
		_log_line("[color=#ff5a36]Player not found.[/color]")
		return
	var norm := arg.replace("-", "_")
	var verb := "[color=#66ff99]Unlocked[/color]" if state else "[color=#ff5a36]Locked[/color]"
	if norm == "all":
		_player.set_ability_unlocked("grapple", state)
		_player.set_ability_unlocked("double_jump", state)
		_player.set_ability_unlocked("spikes", state)
		_log_line(verb + " permanent abilities: [color=#ffd152]grapple[/color], [color=#ffd152]double_jump[/color] and [color=#ffd152]spikes[/color].")
	elif norm == "grapple" or norm == "tether" or norm == "hook" or norm == "1":
		_player.set_ability_unlocked("grapple", state)
		_log_line(verb + " permanent ability: [color=#ffd152]grapple[/color] (Infinite Tether Grapple [RMB]).")
	elif norm == "double_jump" or norm == "doublejump" or norm == "dj" or norm == "jump" or norm == "2":
		_player.set_ability_unlocked("double_jump", state)
		_log_line(verb + " permanent ability: [color=#ffd152]double_jump[/color] (Rechargeable Double Jump [SPACE]).")
	elif norm == "spikes" or norm == "spiked_boots" or norm == "boots" or norm == "3":
		_player.set_ability_unlocked("spikes", state)
		_log_line(verb + " permanent ability: [color=#ffd152]spikes[/color] (Spiked Boots, walk on climbing mesh).")
	else:
		_log_line("[color=#ff5a36]Unknown ability:[/color] '%s'. Use [color=#ffd152]grapple[/color], [color=#ffd152]double_jump[/color], [color=#ffd152]spikes[/color], or [color=#ffd152]all[/color]." % arg)
		return
	if state and not (_player.grapple_unlocked and _player.double_jump_unlocked):
		_handle_unlock_status()
	_refresh_chips("unlocks")


func _handle_tp(arg: String) -> void:
	var avail_locs := _get_available_locations()
	if arg.is_empty() or arg == "list":
		_log_line("[color=#3cd8ff]Teleport Locations for this map (type 'tp <id|number>' or click a button below):[/color]")
		for i in range(avail_locs.size()):
			var loc := avail_locs[i]
			var tag := "[color=#ffd152]" if bool(loc["course"]) else "[color=#3cd8ff]"
			_log_line("  %2d. %s%s[/color]  —  %s" % [i + 1, tag, str(loc["id"]), str(loc["label"])])
		_refresh_chips("tp")
		return

	if _player == null:
		_log_line("[color=#ff5a36]Player not found.[/color]")
		return

	var matched: Dictionary = {}
	if arg.is_valid_int():
		var idx := int(arg) - 1
		if idx >= 0 and idx < avail_locs.size():
			matched = avail_locs[idx]
	else:
		for loc in avail_locs:
			var lid: String = str(loc["id"])
			if lid == arg:
				matched = loc
				break
		if matched.is_empty():
			for loc in avail_locs:
				var lid: String = str(loc["id"])
				var lbl: String = str(loc["label"]).to_lower()
				if lid.contains(arg) or lbl.contains(arg):
					matched = loc
					break

	if matched.is_empty():
		_log_line("[color=#ff5a36]Location not available on this map:[/color] '%s'. Type [color=#ffd152]tp[/color] for available locations." % arg)
		return

	var pos: Vector3 = matched["pos"]
	var yaw: float = float(matched["yaw"])
	var lbl: String = str(matched["label"])
	var is_course: bool = bool(matched["course"])
	var cid: int = int(matched.get("cid", 1))
	var lid_hit: String = str(matched["id"])
	if lid_hit.begins_with("tut_") or lid_hit.begins_with("l1_") or lid_hit.begins_with("l2_") or lid_hit.begins_with("l5_") or lid_hit.begins_with("l6_") or lid_hit.begins_with("l7_") or lid_hit.begins_with("l8_") or lid_hit.begins_with("l9_"):
		for td in get_tree().get_nodes_in_group(&"tutorial_director"):
			if td.has_method(&"cancel_intro_for_teleport"):
				td.call(&"cancel_intro_for_teleport")
	_player.teleport_to_location(pos, yaw, lbl.to_upper(), is_course, cid)
	if lid_hit.begins_with("l1_") or lid_hit.begins_with("l2_") or lid_hit.begins_with("l5_") or lid_hit.begins_with("l6_") or lid_hit.begins_with("l7_") or lid_hit.begins_with("l8_") or lid_hit.begins_with("l9_"):
		_player.tutorial_completed_lock = false
		_player.course_active = true
	if lid_hit == "tut_end":
		_player.tutorial_completed_lock = false
		_player.course_active = true
		var final_rail := get_tree().root.find_child("FinalEscapeRail", true, false)
		if final_rail != null and _player.has_method(&"start_intro_rail_glide"):
			_player.start_intro_rail_glide(final_rail, 14.0, 92.0)
	_log_line("[color=#66ff99]Teleported to[/color] %s  (%.1f, %.1f, %.1f)" % [lbl, pos.x, pos.y, pos.z])


func _handle_give(arg: String) -> void:
	if arg.is_empty() or arg == "list":
		_log_line("[color=#3cd8ff]Available Perks (type 'give <name|number|all>' or click a button below):[/color]")
		for i in range(PERK_ENTRIES.size()):
			var pe := PERK_ENTRIES[i]
			_log_line("  %d. [color=#ffd152]%s[/color]  —  %s (%s)" % [i + 1, str(pe["id"]), str(pe["label"]), str(pe["desc"])])
		_log_line("  *  [color=#ffd152]all[/color]  —  Grant all 9 perks")
		_refresh_chips("give")
		return

	if _player == null:
		_log_line("[color=#ff5a36]Player not found.[/color]")
		return

	if arg == "all":
		for pe in PERK_ENTRIES:
			_player.collect_perk(int(pe["type"]))
		_log_line("[color=#66ff99]Granted all 9 perks![/color]")
		return

	var matched: Dictionary = {}
	if arg.is_valid_int():
		var idx := int(arg) - 1
		if idx >= 0 and idx < PERK_ENTRIES.size():
			matched = PERK_ENTRIES[idx]
	else:
		var norm := arg.replace("-", "_")
		for pe in PERK_ENTRIES:
			var pid: String = str(pe["id"])
			var lbl: String = str(pe["label"]).to_lower().replace(" ", "_")
			if pid == norm or lbl == norm or pid.contains(norm) or lbl.contains(norm):
				matched = pe
				break

	if matched.is_empty():
		_log_line("[color=#ff5a36]Unknown perk:[/color] '%s'. Type [color=#ffd152]give[/color] for the list." % arg)
		return

	var p_type: int = int(matched["type"])
	_player.collect_perk(p_type)
	_log_line("[color=#66ff99]Granted perk:[/color] %s" % str(matched["label"]))


func _handle_spawn(arg: String, count_arg: String = "") -> bool:
	if arg.is_empty() or arg == "list":
		_log_line("[color=#3cd8ff]Available Enemies (type 'spawn <name|number|random> [count]' or click below):[/color]")
		for i in range(ENEMY_ENTRIES.size()):
			var ee := ENEMY_ENTRIES[i]
			_log_line("  %d. [color=#ffd152]%s[/color]  —  %s" % [i + 1, str(ee["id"]), str(ee["label"])])
		_log_line("  *  [color=#ffd152]random[/color]  —  Spawn a random enemy in front of you")
		_refresh_chips("spawn")
		return false

	if _player == null or not is_instance_valid(_player):
		_log_line("[color=#ff5a36]Player not found.[/color]")
		return false

	var matched: Dictionary = {}
	var is_random := (arg == "random" or arg == "rand" or arg == "r")
	if not is_random:
		if arg.is_valid_int():
			var idx := int(arg) - 1
			if idx >= 0 and idx < ENEMY_ENTRIES.size():
				matched = ENEMY_ENTRIES[idx]
		else:
			var norm := arg.replace("-", "_")
			for ee in ENEMY_ENTRIES:
				var eid: String = str(ee["id"])
				var elbl: String = str(ee["label"]).to_lower().replace(" ", "_")
				if eid == norm or elbl == norm or eid.contains(norm) or elbl.contains(norm):
					matched = ee
					break
		if matched.is_empty():
			_log_line("[color=#ff5a36]Unknown enemy:[/color] '%s'. Type [color=#ffd152]spawn[/color] for the list." % arg)
			return false

	var spawn_count := 1
	if count_arg.is_valid_int():
		spawn_count = clampi(int(count_arg), 1, 8)

	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else _player.get_parent()
	if parent_node == null:
		_log_line("[color=#ff5a36]Cannot find active scene to spawn enemy.[/color]")
		return false

	var cam := _player.camera
	var eye_pos := cam.global_position if cam != null else (_player.global_position + Vector3(0.0, 1.55, 0.0))
	var fwd := (-cam.global_basis.z) if cam != null else (-_player.global_basis.z)
	var flat_fwd := Vector3(fwd.x, 0.0, fwd.z)
	if flat_fwd.length_squared() < 0.01:
		flat_fwd = Vector3.FORWARD
	flat_fwd = flat_fwd.normalized()
	var right_v := Vector3.UP.cross(flat_fwd).normalized()

	var space := _player.get_world_3d().direct_space_state
	var dist := 11.5
	if space != null:
		var q_fwd := PhysicsRayQueryParameters3D.create(eye_pos, eye_pos + flat_fwd * dist, 1)
		q_fwd.collide_with_areas = false
		q_fwd.collide_with_bodies = true
		var wall_hit := space.intersect_ray(q_fwd)
		if not wall_hit.is_empty():
			var hit_p: Vector3 = wall_hit["position"]
			dist = maxf(3.2, eye_pos.distance_to(hit_p) - 2.2)

	var base_pt := Vector3(eye_pos.x, _player.global_position.y, eye_pos.z) + flat_fwd * dist
	var spawned_labels: Array[String] = []
	for si in range(spawn_count):
		var pick := ENEMY_ENTRIES[randi() % ENEMY_ENTRIES.size()] if is_random else matched
		var lat_off := (float(si) - float(spawn_count - 1) * 0.5) * 3.0
		var pt := base_pt + right_v * lat_off
		if space != null:
			var q_down := PhysicsRayQueryParameters3D.create(pt + Vector3(0.0, 3.0, 0.0), pt + Vector3(0.0, -24.0, 0.0), 1)
			q_down.collide_with_areas = false
			q_down.collide_with_bodies = true
			var fl_hit := space.intersect_ray(q_down)
			if not fl_hit.is_empty():
				var fh: Vector3 = fl_hit["position"]
				pt.y = fh.y + 0.05

		var en := KineticEnemy.new()
		en.enemy_type = int(pick["type"])
		en.spawn_on_arena_enter = false
		en.patrol_radius = 6.5
		en.position = pt
		parent_node.add_child(en)
		en.trigger_spawn_effect(float(si) * 0.08)
		spawned_labels.append(str(pick["label"]))

	if spawn_count == 1:
		_log_line("[color=#66ff99]Spawned:[/color] %s in front of player." % spawned_labels[0])
	else:
		_log_line("[color=#66ff99]Spawned %d enemies[/color] in front of player." % spawn_count)
	return true


func _parse_toggle_arg(arg: String, current_state: bool) -> bool:
	if arg == "on" or arg == "1" or arg == "true":
		return true
	if arg == "off" or arg == "0" or arg == "false":
		return false
	return not current_state


func _handle_god(arg: String) -> void:
	if _player == null or not is_instance_valid(_player):
		_log_line("[color=#ff5a36]Player not found.[/color]")
		return
	var next_state := _parse_toggle_arg(arg, _player.god_mode)
	_player.set_god_mode(next_state)
	var tag := "[color=#66ff99]ON[/color]" if next_state else "[color=#ff5a36]OFF[/color]"
	_log_line("God-mode: " + tag)
	_refresh_chips("god")


func _handle_noclip(arg: String) -> void:
	if _player == null or not is_instance_valid(_player):
		_log_line("[color=#ff5a36]Player not found.[/color]")
		return
	var next_state := _parse_toggle_arg(arg, _player.noclip_mode)
	_player.set_noclip_mode(next_state)
	var tag := "[color=#66ff99]ON[/color] ([color=#c8d2dc]WASD + SPACE/CTRL + SHIFT boost[/color])" if next_state else "[color=#ff5a36]OFF[/color]"
	_log_line("Noclip: " + tag)
	_refresh_chips("noclip")


func _log_line(bbcode: String) -> void:
	_output.append_text(bbcode + "\n")
