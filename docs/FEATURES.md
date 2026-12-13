# Wemlin 2.9.15: feature inventory and mapping to Wemlin Reloaded

Derived from `Wemlin_2.9.15_APKPure.apk` (package `com.wemlin.android`, built by Netcetera),
using its layouts, menus, string tables and bundled `res/raw/config*.properties`.
The Java code was not decompiled.

## How the original worked

* **Fully offline timetable engine.** Regional "networks" (timetables) were downloaded from
  `http://updates.wemlin.com/wus/manifest.xml` (staging variants for ZVV, VBSG, BLT).
  Departures were computed on the device. Timetables expired yearly
  ("All timetables have expired", "Please update your timetable").
* No real-time data (`departures_display_rt=false`).
* White-label: the same code shipped as "TPF Info" and others (`single_network_behaviour`).

## Features found, and how they map to the new app

| Original (layout / string) | Behaviour | Reloaded |
|---|---|---|
| `activity_departures`, `departures_page_item`, `list_item_departure(_long)` | Departure board for a stop: line badge (colored), destination, time | ✅ `DeparturesScreen`, real-time via OJP with offline fallback |
| `show_relative_absolute_time_switch_in_header`, "Abfahrtszeit in Minuten" / "Absolute Abfahrtszeit" | Toggle between "in 4 min" and "14:32" | ✅ toggle in app bar, default in settings |
| `departures_start_offset=-5`, `departures_end_offset_day=120` | Window from −5 min to +120 min | ✅ from 1 min ago to +2 h (live data refreshes every 30 s) |
| `departures_extended_search`, offsets 600 / 1440, "No departures in the next %1$s hours" | "Search further" (10 h, 24 h) when nothing is found | ✅ "Load later departures" |
| "Tap the line again to display all connections" | Tap a line badge to filter by line | ✅ line filter chips |
| `activity_pearl_chain`, `list_item_pearl_chain` | All stops of a journey ("pearl chain") | ✅ `TripScreen` (OJP TripInfoRequest, or the offline pattern) |
| `fragment_locate_me`, `locate_me_radius=500`, `_extended=3000`, "No stations in %.1f km" | Nearby stops with distance, widen search if empty | ✅ `NearbyScreen` |
| `activity_map`, `activity_show_map`, `map_popup` | Stops on a map | ✅ map view on the Nearby tab, OpenStreetMap via `flutter_map` (no Google key) |
| `activity_stations_search`, `autocomplete_list_item` | Stop search with autocomplete | ✅ offline stop index, OJP search as fallback |
| `favorite_timetable_list_item_sortable`, "Add to favorites", "No favorite stops yet" | Favorites, reorderable | ✅ |
| `fragment_recent`, `action_clear_recent`, `action_sort_recent` | Recently viewed stops | ✅ |
| `activity_network_info`, `fragment_manage_timetables`, "Available Timetables", "Are you sure you want to delete the selected timetable?" | Download / update / delete regional timetables | ✅ one national pack for all of Switzerland (Settings), updated from the pipeline |
| `activity_no_timetables`, "Please switch to «Setup» to install a timetable first" | First-run setup | ✅ hint on the Favorites tab; online works without the pack |
| `service_alert_layout`, `alert_red_*`, `alert_yellow` | Service alerts | ✅ situations from OJP shown as banners |
| `timetable_by_stop`, `activity_lines_list`, `activity_timetable_departures`, `departures_by_hour_item` | Lines at a stop, timetable by hour | ⏳ later departures (10 h / 24 h) are there; a by-hour table view is still to do |
| `widget_departures`, `departures_widget_info` | Home-screen widget with departures of a stop | ⏳ phase 2 (needs native Android and iOS WidgetKit code) |
| `activity_settings_watch*`, `activity_time_interval`, "Repeat on these days" | Android Wear notifications for stops at given times/days | ⏳ phase 2 (scheduled notifications first, watches through system mirroring) |
| `fab_tickets`, "Buy Tickets" | Open a ticket app | ⏳ optional deep link to SBB Mobile / FAIRTIQ |
| `activity_about`, feedback mail with OS version | About / feedback | ✅ About section in Settings |
