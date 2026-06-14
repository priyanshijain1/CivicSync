# Phase 8: IoT Integration — `civic-iot`

## Project Overview

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks). This phase adds IoT sensor integration to automatically detect and report issues without citizen intervention. Smart sensors monitor waste bins, water pressure, and streetlights to create auto-generated complaints.

**Business Problem:** Many municipal issues go unreported for days until citizens complain. Smart bins overflow before collection, water leaks waste thousands of liters before detection, streetlights stay broken for weeks. Reactive complaint resolution is slow — preventive detection saves time and money.

---

## What This Phase Delivers

Phase 8 adds IoT hardware integration for automatic issue detection and reporting. Sensors monitor critical infrastructure and file complaints automatically when thresholds are breached.

### Features
- Smart bin fill-level sensors → auto-generate garbage collection complaint at 80% fill
- Water pressure sensors → auto-detect leaks (pressure drop anomalies)
- Streetlight monitoring → auto-report outages (current sensor + light sensor)
- Real-time sensor data dashboard
- Manual override: citizens can still report via existing channels
- Predictive fill: ML estimates when bin will be full and schedules collection

### Pre-requisite
- Phase 1 (civic-core) for base complaint pipeline and department routing

---

## Full Tech Stack (Phase 8 Only)

| Component | Technology | Purpose |
|-----------|-----------|---------|
| MQTT Broker | EMQX (or Mosquitto for small scale) | IoT device message broker |
| IoT Firmware | ESP32 / Arduino + C++ | Sensor reading and transmission |
| Sensors | Ultrasonic (HC-SR04), Current sensor (ACS712), Light sensor (LDR) | Bin level, streetlight status |
| Time-Series DB | InfluxDB | Sensor data storage |
| Visualization | Grafana | Sensor live dashboards |
| IoT Ingestion Service | Node.js (MQTT.js) | Subscribe to sensor topics, process data |
| Alert Engine | Node.js | Threshold evaluation, complaint generation |
| PostgreSQL | Phase 1 DB (shared) | Auto-generated complaint records |
| Redis | Phase 1 cache | Sensor state cache, dedup window |

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│                   Sensor Layer                         │
│                                                       │
│  ┌────────────────┐  ┌────────────────┐  ┌─────────┐ │
│  │  Smart Bin     │  │  Water Pressure│  │Streetlight│ │
│  │  Sensor        │  │  Sensor        │  │ Sensor   │ │
│  │                │  │                │  │          │ │
│  │  ESP32 +       │  │  ESP32 +       │  │ ESP32 + │ │
│  │  HC-SR04       │  │  Pressure      │  │ ACS712 +│ │
│  │  Ultrasonic    │  │  Transducer    │  │ LDR     │ │
│  └───────┬────────┘  └───────┬────────┘  └────┬────┘ │
│          │                   │                 │      │
│          └───────────────────┼─────────────────┘      │
│                              │                        │
│                       Wi-Fi / LoRaWAN                 │
└──────────────────────────────┼────────────────────────┘
                               │
┌──────────────────────────────▼────────────────────────┐
│                    MQTT Broker (EMQX)                  │
│                                                       │
│  Topics:                                               │
│  /city/smartbin/{bin_id}/level                         │
│  /city/water/{sensor_id}/pressure                      │
│  /city/streetlight/{light_id}/status                   │
│  /city/smartbin/{bin_id}/health                        │
└──────────────────────┬────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│               IoT Ingestion Service                    │
│                                                       │
│  ┌─────────────────────┐  ┌────────────────────────┐ │
│  │  MQTT Subscriber    │  │  Data Processor        │ │
│  │                     │  │                        │ │
│  │  Subscribe to all   │  │  - Validate payload    │ │
│  │  /city/# topics     │  │  - Convert units       │ │
│  │  Parse JSON payload │  │  - Store in InfluxDB   │ │
│  │  Ack messages       │  │  - Update Redis state  │ │
│  └─────────────────────┘  └───────────┬────────────┘ │
│                                        │              │
│  ┌─────────────────────────────────────▼───────────┐ │
│  │              Alert Engine                        │ │
│  │                                                  │ │
│  │  Each device has threshold rules:                │ │
│  │  - Bin level > 80% → garbage complaint          │ │
│  │  - Bin level > 95% → urgent garbage complaint   │ │
│  │  - Water pressure < 2 bar → leak alert          │ │
│  │  - Streetlight current = 0 & LDR dark → outage  │ │
│  │                                                  │ │
│  │  Dedup window: don't re-create if open complaint │ │
│  └──────────────────────────────────────────────────┘ │
└──────────────────────┬────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│                 Data Visualization                     │
│                                                       │
│  ┌─────────────────────┐  ┌────────────────────────┐ │
│  │  Grafana            │  │  Admin Dashboard        │ │
│  │                     │  │  (React)               │ │
│  │  - Real-time charts │  │                        │ │
│  │  - Sensor map       │  │  - Sensor status cards │ │
│  │  - Historical data  │  │  - Auto-complaint log  │ │
│  │  - Alert history    │  │  - Manual override     │ │
│  └─────────────────────┘  └────────────────────────┘ │
│                                                       │
│  ┌────────────────────────────────────────────┐      │
│  │  InfluxDB                                   │      │
│  │  - sensor_data measurement                  │      │
│  │  - Tags: device_id, device_type, location   │      │
│  │  - Fields: level, pressure, current, etc.   │      │
│  └────────────────────────────────────────────┘      │
└──────────────────────────────────────────────────────┘
```

---

## Data Models (Additions)

### IoTDevice
```json
{
  "id": "uuid",
  "device_type": "enum: smart_bin | water_pressure | streetlight",
  "device_id": "string (unique hardware ID)",
  "name": "string (e.g., Bin-Ward12-001)",
  "location": "geography(Point, 4326)",
  "ward": "string",
  "department_id": "uuid (FK, responsible dept)",
  "firmware_version": "string",
  "battery_level": "float (nullable)",
  "last_seen_at": "timestamp",
  "status": "enum: active | inactive | error",
  "config": "jsonb (threshold values, reporting interval)",
  "created_at": "timestamp",
  "installed_at": "timestamp"
}
```

### IoTDeviceConfig
```json
{
  "smart_bin": {
    "fill_threshold_pct": 80,
    "urgent_threshold_pct": 95,
    "reporting_interval_sec": 300,
    "deep_sleep_interval_sec": 3600
  },
  "water_pressure": {
    "normal_min_bar": 2.0,
    "normal_max_bar": 5.0,
    "leak_drop_threshold": 0.5,
    "reporting_interval_sec": 60
  },
  "streetlight": {
    "current_threshold_ma": 100,
    "dark_threshold_lux": 50,
    "reporting_interval_sec": 600
  }
}
```

### AutoGeneratedComplaint
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK to complaints)",
  "device_id": "uuid (FK to IoT devices)",
  "trigger_reason": "string (e.g., fill_level_80pct, pressure_drop, no_current)",
  "sensor_reading": "jsonb (snapshot of values at trigger)",
  "suppressed": "boolean (was duplicate prevented?)",
  "created_at": "timestamp"
}
```

### InfluxDB Measurement Schema
```
Measurement: sensor_data
Tags:
  - device_type: string
  - device_id: string  
  - ward: string
Fields:
  - fill_level: float (0-100, for bins)
  - pressure_bar: float (for water)
  - current_ma: float (for streetlights)
  - light_lux: float (for streetlights)
  - battery_v: float
  - rssi: float (signal strength)
  - temperature_c: float
Timestamp: time
```

---

## API Endpoints (Additions)

### IoT Devices (Admin)
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/iot/devices | List all devices with status |
| POST | /api/iot/devices | Register a new device |
| GET | /api/iot/devices/:id | Device detail + latest readings |
| PATCH | /api/iot/devices/:id | Update device config |
| POST | /api/iot/devices/:id/test | Send test reading |

### Auto-Complaints
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/iot/auto-complaints | Log of auto-generated complaints |
| GET | /api/iot/auto-complaints/stats | Suppression rate, trigger counts |

### Sensor Data
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/iot/sensors/:deviceId/history | Historical sensor data (from InfluxDB) |
| GET | /api/iot/sensors/live | Latest reading from each device |

### MQTT (for devices only, not browser)
| Topic | Direction | Payload |
|-------|-----------|---------|
| /city/smartbin/{id}/level | Device → Server | `{"fill_pct": 65, "battery_v": 3.7, "rssi": -65}` |
| /city/water/{id}/pressure | Device → Server | `{"pressure_bar": 3.2, "battery_v": 3.8}` |
| /city/streetlight/{id}/status | Device → Server | `{"current_ma": 340, "light_lux": 12, "is_night": true}` |
| /city/{type}/{id}/config | Server → Device | `{"reporting_interval": 600}` |

---

## Implementation Plan

### Step 1: MQTT Broker Setup
- Deploy EMQX (Docker) with authentication
- Configure TLS for device-to-broker security
- Set up topic permissions (devices can only publish to their own topic)
- Enable persistence for offline messages (QoS 1 or 2)

### Step 2: IoT Ingestion Service
- Node.js service subscribing to /city/# via MQTT.js
- Payload validation (JSON schema validation per device type)
- Parse and store in InfluxDB
- Update Redis with latest reading per device (real-time state)
- Handle device heartbeat (if no data in 15 min, mark device inactive)
- Store raw payload in PostgreSQL for audit (optional, but useful)

### Step 3: Alert Engine
- On each sensor reading, evaluate thresholds:

| Device Type | Condition | Action |
|-------------|-----------|--------|
| Smart Bin | fill_pct > 80 | Create garbage complaint (normal priority) |
| Smart Bin | fill_pct > 95 | Create urgent garbage complaint |
| Water Pressure | pressure_bar < 2.0 | Create water leak complaint |
| Water Pressure | pressure_bar dropped > 0.5 in last 5 min | Create leak alert |
| Water Pressure | pressure_bar > 6.0 | Create high pressure alert (burst risk) |
| Streetlight | current_ma < 100 AND light_lux < 50 AND is_night=true | Create streetlight outage |
| Streetlight | current_ma = 0 (no power) | Create electricity complaint |

- Dedup window: before creating complaint, check for OPEN complaint with same device_id in last 24 hours
- If duplicate exists, increment counter on existing complaint (this device triggered N times)
- Store auto_complaint record for audit

### Step 4: Firmware Development — Smart Bin
```
ESP32 Wiring:
- HC-SR04 Ultrasonic: Trig→GPIO5, Echo→GPIO18
- Deep sleep between readings (5 min interval = 1 month battery)
```

```cpp
#include <WiFi.h>
#include <PubSubClient.h>
#include <ArduinoJson.h>

const int TRIG_PIN = 5;
const int ECHO_PIN = 18;
const int BATT_PIN = 34;  // Voltage divider to measure battery

const char* DEVICE_ID = "BIN-W12-001";
const char* MQTT_TOPIC = "/city/smartbin/BIN-W12-001/level";

WiFiClient espClient;
PubSubClient client(espClient);

float measureDistance() {
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);
  
  long duration = pulseIn(ECHO_PIN, HIGH);
  float distance = duration * 0.034 / 2;  // cm
  return distance;
}

float measureBattery() {
  int raw = analogRead(BATT_PIN);
  return (raw / 4095.0) * 3.3 * 2;  // Voltage divider (R1=R2)
}

void publishData() {
  float distance = measureDistance();
  float bin_height = 100.0;  // cm, configured per bin
  float fill_pct = ((bin_height - distance) / bin_height) * 100;
  fill_pct = constrain(fill_pct, 0, 100);
  
  StaticJsonDocument<200> doc;
  doc["fill_pct"] = fill_pct;
  doc["battery_v"] = measureBattery();
  doc["rssi"] = WiFi.RSSI();
  
  char buffer[200];
  serializeJson(doc, buffer);
  client.publish(MQTT_TOPIC, buffer);
}

void setup() {
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
  
  WiFi.begin("SSID", "PASSWORD");
  // Connect...
  
  client.setServer("mqtt.cityplatform.com", 8883);
  // Connect with TLS...
  
  publishData();
  
  // Deep sleep for 5 minutes
  esp_sleep_enable_timer_wakeup(300 * 1000000);
  esp_deep_sleep_start();
}

void loop() {
  // Never reached due to deep sleep
}
```

### Step 5: Predictive Fill (Smart Bin ML)
- Collect historical bin fill data from InfluxDB
- Build simple model: linear regression of fill rate per hour
- For each bin: given current fill level + historical fill rate, predict time to 100%
- If predicted fill within next 4 hours → pre-schedule collection
- Display on dashboard: "Bin W12-001 predicted full at 3:00 PM"

### Step 6: Grafana Dashboard
- Real-time sensor values (latest per device)
- Map view: device locations with status indicators (green/yellow/red)
- Time-series charts: fill level trends, pressure trends
- Battery level alerts (deployments last longer with monitoring)
- Auto-complaint rate: how many triggered, how many suppressed

### Step 7: Admin Dashboard Integration
- IoT section in main admin dashboard (React)
- Device list with status (online/offline/error)
- Map view of all devices
- Sensor reading cards (latest value per device)
- Auto-complaint log: when triggered, why, was it suppressed
- Manual trigger: admin can manually trigger complaint from sensor reading

---

## Hardware Bill of Materials

### Smart Bin (per unit)
| Component | Cost | Quantity |
|-----------|------|----------|
| ESP32 Dev Board | $4 | 1 |
| HC-SR04 Ultrasonic | $1 | 1 |
| 18650 Battery + Holder | $3 | 1 |
| TP4056 Charger | $0.50 | 1 |
| Enclosure (IP65) | $3 | 1 |
| **Total per bin** | **~$12** | |

### Water Pressure Sensor (per unit)
| Component | Cost | Quantity |
|-----------|------|----------|
| ESP32 | $4 | 1 |
| 0-10 Bar Pressure Transducer | $15 | 1 |
| ADS1115 ADC (if analog sensor) | $3 | 1 |
| Battery + enclosure | $5 | 1 |
| **Total per sensor** | **~$27** | |

### Streetlight Monitor (per unit)
| Component | Cost | Quantity |
|-----------|------|----------|
| ESP32 | $4 | 1 |
| ACS712 Current Sensor (5A) | $2 | 1 |
| LDR + 10K resistor | $0.50 | 1 |
| **Total per monitor** | **~$7** | |

---

## Testing Strategy

### Unit Tests
- MQTT message parser: valid JSON payloads, invalid payloads, missing fields
- Alert threshold engine: correct trigger at exact thresholds
- Dedup window: same device triggers within window → suppressed; outside window → new complaint
- InfluxDB query builder: correct time range aggregations

### Integration Tests
- MQTT broker → ingestion service → InfluxDB → verify data stored
- MQTT message at 80% fill → auto-complaint created → verify category = garbage
- MQTT message at 80% fill again within 1 hour → suppressed (no new complaint)
- Device offline for 30 min → marked as inactive
- Manual test: publish MQTT message via mosquitto_pub → verify end-to-end

### Hardware Tests
- Smart bin: fill with objects at measured levels → verify reported percentage within 5%
- Water sensor: apply known pressure → verify reported value within 3%
- Streetlight: cover sensor (simulate night) → verify correct reading
- Battery life: measure current draw, compute expected battery life (target: 6 months)

---

## Acceptance Criteria

- [ ] Smart bin sensor reports fill level every 5 minutes
- [ ] Bin at 80% fill → auto-complaint created and routed to sanitation department
- [ ] Same bin triggers again within 1 hour → suppressed (no duplicate)
- [ ] Bin at 95% fill → urgent complaint created (higher priority)
- [ ] Water pressure sensor reports pressure every 60 seconds
- [ ] Pressure drops below 2 bar → auto-complaint for water leak
- [ ] Streetlight sensor detects no current during night → auto-complaint for outage
- [ ] IoT ingestion service handles 1000+ devices simultaneously
- [ ] Grafana dashboard shows real-time sensor values and charts
- [ ] Admin dashboard shows device list with online/offline status
- [ ] Admin can view historical sensor data for any device
- [ ] Admin can manually trigger complaint from a sensor reading
- [ ] Battery level below 20% → alert sent to maintenance team
- [ ] Device offline for 15+ minutes → marked as inactive in dashboard
- [ ] Predictive fill estimates time-to-full within ±30 minutes
