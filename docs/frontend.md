# Grovia Mobile — Frontend Documentation

The mobile app is a Flutter application targeting Android and iOS. It talks to the Grovia hub over REST and MQTT and lets a gardener monitor plants, view sensor readings, get care suggestions, and trigger irrigation — all from their phone on the local Wi-Fi network.

---

## Navigation structure

```
App launch
└── HomeScreen                    ← always the first screen
    ├── AddPlantFlow              ← FAB (+ button)
    ├── MetricManagerScreen       ← toolbar (tune icon)
    ├── SettingsScreen            ← toolbar (settings icon)
    └── PlantListScreen           ← tap a type card
        └── PlantDetailScreen     ← tap a plant row
```

Every screen transition uses a standard full-page push; the back button returns to the previous screen.

---

## Screens

### HomeScreen

**File:** `lib/features/home/home_screen.dart`

The landing screen. Shows all plants grouped by type in a 2-column card grid. Each card shows the plant type name and a count badge (number of plants of that type). Tapping a card opens `PlantListScreen` filtered to that type.

**Toolbar actions:**
- Tune icon → `MetricManagerScreen`
- Settings icon → `SettingsScreen`

**FAB (floating + button):** opens `AddPlantFlow`

**Empty state:** the grid is invisible (no placeholder text) when there are no plants yet.

**Loading state:** a centered spinner while the plant list is being fetched from the hub.

**Error state:** centered text "Failed to load plants" if the request fails.

The screen also activates the hub event listener in the background so that when a plant or metric is deleted from any other client (or another device), the grid updates automatically without requiring a manual refresh.

---

### PlantListScreen

**File:** `lib/features/plants/plant_list_screen.dart`

A scrollable list of all plants belonging to one type (e.g. all "Tomato" plants). Shown after tapping a type card on the home screen.

**App bar title:** the plant type name (e.g. "Tomato"), falling back to the raw type ID if no name is available.

Each row shows:
- A small colored dot (health indicator) on the left
- The plant's name

**Health indicator colors:**

| Color | Meaning |
|-------|---------|
| Green | All sensor readings are within their desired thresholds |
| Yellow | At least one reading is outside thresholds but none are critically so |
| Red | At least one reading is critically out of range |
| Grey | No sensor data available for this plant |

Tapping a row opens `PlantDetailScreen` for that plant.

---

### PlantDetailScreen

**File:** `lib/features/plants/plant_detail_screen.dart`

The main monitoring screen for a single plant. Scrollable vertical layout with three sections:

**App bar title:** the plant name.

#### Metrics section

A row per metric associated with this plant. Each row shows:
- The metric label (e.g. "Soil Moisture") on the left
- The desired range (e.g. "30–70%") in the middle, if thresholds are configured
- A status chip on the right

**Status chip states:**

| Chip text | Background | Condition |
|-----------|------------|-----------|
| `No Data` | default | No reading received yet |
| `22.5%` | default | Reading exists but no threshold is configured |
| `Low 22.5%` | orange | Reading is below the desired minimum |
| `High 85.2%` | red | Reading is above the desired maximum |
| `OK 45.0%` | green | Reading is within the desired range |

#### Suggestions section

A list of care recommendation cards. Each card contains a plain-text message. Cards only appear when there is at least one suggestion; the section is invisible otherwise.

Examples of suggestion text:
- "Soil moisture is low — consider watering." (static engine)
- "Your tomato plant appears healthy based on current conditions." (AI engine)

#### Irrigation button

Visible only when the plant has a paired sensor node. Toggles between two states:

| Button text | Action |
|-------------|--------|
| `Start Watering` | Sends a trigger command to the hub; button changes to "Stop Watering" |
| `Stop Watering` | Sends a stop command to the hub; button returns to "Start Watering" |

A snackbar confirms success or failure for each action. The hub enforces a safety cap (default 5 minutes) and automatically stops irrigation even if the app is closed.

---

### AddPlantFlow

**File:** `lib/features/plants/add_plant_flow.dart`

A 3-step wizard for creating a new plant. The steps are stacked — navigating "back" exits the whole flow (it does not step back within the wizard).

#### Step 1 — Species search

A text field with a live search result list below it. Typing queries the hub's species search endpoint (backed by OpenPlantbook / Trefle). Results show the scientific name and common name. Tapping a result advances to step 2.

#### Step 2 — Name and thresholds

- **Plant name field** — free text, max 128 characters. Required before confirming.
- **Threshold rows** — one row per metric returned by the species conditions lookup. Each row shows:
  - The metric ID on the left
  - Min and Max number fields (pre-filled from species data)
  - A chip showing the data source: `openplantbook`, `trefle`, or `manual` (the chip updates to `manual` when the user edits the values)
- **Confirm button** — disabled while the create request is in flight. Validates that all min/max pairs are valid numbers and that max > min. Shows a snackbar on failure.

On success the plant is created and the flow advances to step 3.

#### Step 3 — Pair sensor node

A list of all registered sensor nodes. Each row has a "Pair" button that links the node to the newly created plant (sets which physical device monitors it).

- The Pair button is disabled while the pairing request is in flight.
- A "Skip" button at the bottom exits the flow without pairing; the plant can be paired later.

---

### MetricManagerScreen

**File:** `lib/features/metrics/metric_manager_screen.dart`

A list of all metric configurations defined on the hub (e.g. "Soil Moisture", "Temperature"). Metrics are global — they describe sensor types that any plant can use.

**Toolbar action:** a `+` icon button opens an Add Metric dialog.

Each row shows the metric label and a delete (trash) icon button.

**Add Metric dialog fields:**

| Field | Max length | Notes |
|-------|-----------|-------|
| Label | 128 | Human-readable name shown in the UI (e.g. "Soil Moisture") |
| ID | 64 | Identifier used by sensors (e.g. "soil_moisture"); pattern `[A-Za-z0-9_-]` |
| Unit | 16 | Display unit (e.g. "%", "°C") |
| Sensor Type | 64 | Hardware category (e.g. "capacitive") |

The Add button is disabled if the ID field is empty. A snackbar confirms success or failure.

Deleting a metric removes it from all plants globally. A snackbar confirms failure (deletion itself has no confirmation dialog).

---

### SettingsScreen

**File:** `lib/features/settings/settings_screen.dart`

Hub-wide settings, scrollable vertical layout with three sections.

#### Suggestion Mode

Shows the current mode ("Static" or "AI (GPT)") and a toggle button.

- **Static mode:** suggestions are computed on the hub using condition codes defined on each metric. No external API required. Works fully offline on the LAN.
- **AI (GPT) mode:** suggestions are generated by OpenAI GPT using the current readings and thresholds. Requires a GPT API key to be configured first.

Switching to AI mode without a configured API key shows an inline red error message instead of toggling.

#### GPT API Key

A password field (input is masked). Hint text changes based on whether a key is already saved:
- No key set: `sk-...`
- Key already saved: `(key already set — enter to replace)`

A spinner appears inside the field while the save request is in flight. The Save API Key button is disabled during this time.

The hub never returns the full key — the mobile app only ever sees the first 4 characters followed by `***` (e.g. `sk-p***`). This display is only shown in the hint text logic; the actual value in the field is always blank after saving.

#### Hub URL (manual override)

Allows bypassing mDNS discovery by entering a fixed IP address. Useful when mDNS is blocked on the network.

- Format: `http://192.168.1.x:8000` or `https://...`
- Leave blank to revert to automatic mDNS discovery.
- An inline error snackbar is shown if the URL does not start with `http://` or `https://`.
- Saving triggers immediate re-discovery using the new URL.

---

## App lifecycle behaviour

When the app is sent to the background (phone locked, another app opened), the MQTT connection is disconnected to save battery and free connection slots on the hub's broker.

When the app returns to the foreground, it reconnects to MQTT and refreshes all data from the hub over REST. This ensures the UI reflects any changes that happened while the app was away (plants added or removed by another client, new sensor readings, updated settings).

---

## Hub discovery

On first launch, the app broadcasts an mDNS query on the local network and waits up to 10 seconds for the hub to respond. If the hub responds, its IP and MQTT port are stored in memory for the session.

If mDNS fails (timeout or network policy blocks it), the user can enter the hub's IP address manually in Settings → Hub URL.

The MQTT client ID is generated once on first launch and stored persistently on the device, so the hub's MQTT broker can deliver any queued messages that arrived while the app was offline.

---

## Real-time updates via MQTT

The app subscribes to `grovia/hub/events/+`. Two events are published by the hub:

| Event | What the app does |
|-------|------------------|
| `plant_removed` | Refreshes the plant list on the home screen |
| `metric_removed` | Refreshes the metrics list on MetricManagerScreen |

Sensor readings are received directly from nodes via MQTT (`grovia/nodes/+/metrics`) and update the reading displays in PlantDetailScreen in real time.

---

## Error handling

All network errors are surfaced as snackbars with a short descriptive message. The UI never crashes on a failed request — loading states fall back to empty or show an error message inline.

| Situation | What the user sees |
|-----------|-------------------|
| Hub not reachable at launch | Spinner (discovery still running) |
| REST request fails | "Failed to load [thing]" text in the relevant section |
| Create/update/delete fails | Snackbar at the bottom of the screen |
| Invalid form input | Snackbar with specific validation message |
