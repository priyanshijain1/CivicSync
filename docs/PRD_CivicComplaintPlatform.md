# Product Requirements Document: Civic Complaint Resolution Platform

**Status:** Draft v1
**Date:** 2026-06-13

---

## 1. Executive Summary

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks) via a mobile app or SMS. AI auto-categorizes, de-duplicates, and routes complaints to the correct municipal department. Citizens receive real-time status updates via SMS/push notification. The system learns from past complaints to predict high-risk areas and recommend preventive maintenance.

---

## 2. Problem Statement

Municipalities receive thousands of monthly complaints via phone calls, WhatsApp, and walk-ins. Each complaint is manually logged, categorized, and forwarded — a process that takes 2-5 days before any action begins.

**Impact:**
- 30-40% of complaints are lost or misrouted
- Average first-response time: 4.2 days
- Duplicate complaints waste 25% of operator time
- Citizens have no visibility into complaint status
- No data-driven preventive maintenance

---

## 3. Target Users

| User | Need |
|------|------|
| **Citizen** | Report issue in under 30 seconds; track status; receive updates |
| **Municipal Operator** | Auto-categorized, de-duplicated complaints; simple dashboard |
| **Department Worker** | Receive assigned complaints; update status; attach photos |
| **Municipal Admin** | Analytics: resolution times, hotspots, department performance |
| **Mayor/Council** | City-wide dashboards; data for budget/infrastructure decisions |

---

## 4. Goals & Non-Goals

### Goals
- Complaint submission in ≤30 seconds (mobile/SMS)
- AI auto-categorization accuracy ≥90%
- De-duplication: identify ≥85% of duplicate complaints
- First-response time: ≤4 hours (from 4.2 days)
- End-to-end resolution tracking with citizen visibility

### Non-Goals (v1)
- Not a full ERP/municipal management system
- No payment/grievance redressal
- No real-time IoT sensor integration
- No multi-language support (MVP = English + 1 regional language)

---

## 5. User Stories

### P0 (MVP — must have)

| ID | Story | Acceptance Criteria |
|----|-------|-------------------|
| F-01 | **Report via app** | Citizen opens app, snap photo, selects category (or auto), drops pin on map, submits. <30s. |
| F-02 | **Report via SMS** | Citizen texts "pothole near Main St" to a shortcode. Auto-replies with ticket ID. |
| F-03 | **Auto-categorize** | AI reads complaint text/image → assigns department (roads, water, electricity, sanitation). ≥90% accuracy. |
| F-04 | **De-duplicate** | System checks existing open complaints within 100m radius. If match found, citizen gets existing ticket ID. |
| F-05 | **Route to department** | Complaint appears in department dashboard. Worker gets SMS. |
| F-06 | **Status updates** | Status changes (received → assigned → in-progress → resolved) trigger SMS/push to citizen. |
| F-07 | **Citizen dashboard** | View all my complaints, status, expected resolution date. |
| F-08 | **Department dashboard** | Queue of assigned complaints; update status; attach resolution photo. |

### P1 (v2 — high value)

| ID | Story |
|----|-------|
| F-09 | **Admin analytics** | Charts: resolution time by department, hotspot map, complaint volume trends |
| F-10 | **Recurring issue detection** | Flag locations with >3 complaints in 30 days → alert admin |
| F-11 | **Photo-based categorization** | CV model detects issue type from photo alone (pothole vs garbage vs water leak) |
| F-12 | **Expected resolution time** | ML predicts resolution time based on department, severity, historical data |
| F-13 | **Escalation** | Complaint unresolved beyond SLA → auto-escalate to supervisor |

### P2 (v3 — future)

| ID | Story |
|----|-------|
| F-14 | **Preventive maintenance** | Predict high-risk areas from weather + historical data and schedule pre-emptive work |
| F-15 | **WhatsApp bot** | Report via WhatsApp (richer than SMS, photos + location sharing) |
| F-16 | **Multi-language** | 10+ Indian languages via NLP |
| F-17 | **Public dashboard** | Real-time city complaint map (anonymized) for transparency |
| F-18 | **IoT sensors** | Auto-generate complaints from water pressure sensors, smart bin fill-level, etc. |

---

## 6. Technical Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Client Layer                          │
│  ┌──────────┐  ┌──────────┐  ┌─────────────────────┐   │
│  │  Mobile  │  │   SMS    │  │   Admin Web App     │   │
│  │  (React  │  │ (Twilio) │  │   (React + Mapbox)  │   │
│  │  Native) │  │          │  │                     │   │
│  └──────────┘  └──────────┘  └─────────────────────┘   │
└──────────────────────┬──────────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────────┐
│                    API Gateway (Express)                 │
│  ┌──────────┐  ┌──────────┐  ┌─────────────────────┐   │
│  │  Auth    │  │  Rate    │  │   WebSocket         │   │
│  │ (JWT)    │  │  Limiter │  │   (Real-time)       │   │
│  └──────────┘  └──────────┘  └─────────────────────┘   │
└──────────────────────┬──────────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────────┐
│                 Service Layer (Node.js)                  │
│                                                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────────┐   │
│  │ Complaint │  │  AI      │  │   Notification       │   │
│  │  Service  │  │  Service │  │   Service            │   │
│  └──────────┘  └──────────┘  └──────────────────────┘   │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────────┐   │
│  │  User    │  │  Dept    │  │   Analytics          │   │
│  │  Service │  │  Service │  │   Service            │   │
│  └──────────┘  └──────────┘  └──────────────────────┘   │
└────────┬──────────┬──────────┬───────────────────────────┘
         │          │          │
┌────────▼──┐ ┌────▼────┐ ┌───▼────────────┐
│ PostgreSQL│ │  Qdrant  │ │   Redis        │
│ (Primary) │ │ (Vector) │ │   (Cache/Sess) │
│           │ │         │ │                │
│ - Users   │ │ - Docs  │ │ - Sessions     │
│- Complaints│ │- Embed  │ │ - Rate Limiter │
│- Depts    │ │- Sim    │ │ - Geo Cache    │
│- History  │ │ Search  │ │                │
└───────────┘ └─────────┘ └────────────────┘
```

### Component Details

| Component | Tech | Purpose |
|-----------|------|---------|
| Mobile App | React Native | Cross-platform citizen app |
| Admin Web | React + Mapbox GL | Dashboards for dept workers + admins |
| SMS Gateway | Twilio | Ingress (report) + egress (updates) |
| API Gateway | Express + Helmet + Rate-limiter | Auth, validation, throttling |
| Complaint Service | Node.js | CRUD, geo-queries, status machine |
| AI Service | LangChain + OpenAI/Qdrant | Categorization, de-dupe, RAG |
| Notification | Node.js + Twilio + FCM | SMS + push notifications |
| Analytics | Node.js + D3.js | Dashboards, trend detection, ML predictions |
| Primary DB | PostgreSQL + PostGIS | All transactional data, geo-spatial queries |
| Vector DB | Qdrant | Semantic similarity for de-dupe + RAG |
| Cache | Redis | Session store, rate limits, hot data |

### Data Flow

```
1. Citizen submits complaint (app/SMS)
2. AI Service classifies (category, severity, department)
3. De-duplication check (semantic + geo proximity)
4. If duplicate → return existing ticket ID
5. If new → save to PostgreSQL with geolocation
6. Embed complaint text → store in Qdrant
7. Route to department → SMS worker
8. Citizen receives acknowledgment with ticket ID
9. Status transitions trigger SMS/push updates
```

---

## 7. Phased Implementation Plan

Each phase is independently deployable and adds value on its own.

---

### PHASE 1: Core Complaint Pipeline (MVP)
**Bundle Name:** `civic-core`

#### What it delivers
- Citizen can report complaint via mobile app (photo + pin on map)
- Complaint saved with category + location
- Department worker dashboard to view and update status
- Citizen gets ticket ID + SMS on status change

#### Tech stack
- React Native (mobile app)
- React + Mapbox GL (admin dashboard)
- Express (API)
- PostgreSQL + PostGIS (data)
- Twilio (SMS)
- JWT Auth

#### What's NOT included
- No AI categorization (manual category selection by citizen)
- No de-duplication
- No RAG/knowledge graph
- No analytics

#### Independent bundle
```json
{
  "name": "civic-core",
  "services": ["api-gateway", "complaint-service", "notification-service", "user-service", "dept-service"],
  "infra": ["postgres", "redis", "mapbox"],
  "apps": ["mobile-app", "admin-web"],
  "cost": "~$150/mo infra (2x t3.medium + RDS)",
  "team": "1 backend, 1 frontend, 1 mobile"
}
```

#### Acceptance
- Citizen submits complaint via app → appears in department dashboard → worker updates status → citizen gets SMS

---

### PHASE 2: AI Categorization & De-duplication
**Bundle Name:** `civic-ai`

#### What it delivers
- Auto-categorization of complaints using LLM
- De-duplication via semantic + geo proximity
- SMS-based complaint reporting (text to shortcode)
- Photo-based categorization (basic CNN)

#### Tech stack additions
- LangChain (AI orchestration)
- OpenAI API / local LLM (categorization)
- Qdrant (vector DB for de-dupe)
- Twilio SMS ingress

#### What's NOT included
- Advanced analytics
- Predictive maintenance
- Escalation engine

#### Independent bundle
```json
{
  "name": "civic-ai",
  "depends_on": ["civic-core"],
  "new_services": ["ai-service"],
  "new_infra": ["qdrant", "openai-api"],
  "cost": "~$400/mo (OpenAI API ~$200 + Qdrant ~$50 + compute)",
  "team": "1 ML engineer, 1 backend"
}
```

#### Acceptance
- Text "broken streetlight near park road" → auto-categorized as "Street Lighting" → routed to electricity dept
- Second report of same pothole → returns existing ticket instead of creating duplicate

---

### PHASE 3: Citizen Portal & Real-time Tracking
**Bundle Name:** `civic-tracking`

#### What it delivers
- Full citizen dashboard (all complaints, status, history)
- Real-time WebSocket updates (status changes pushed live)
- In-app chat with department worker
- Rating/review system after resolution

#### Tech stack additions
- WebSocket (Socket.io)
- React Native dashboard enhancements
- In-app chat (WebSocket + MongoDB for history)

#### Independent bundle
```json
{
  "name": "civic-tracking",
  "depends_on": ["civic-core"],
  "new_services": ["websocket-service", "chat-service"],
  "new_infra": ["socket.io", "mongodb (optional for chat)"],
  "apps": ["mobile-app-update", "citizen-web-portal"],
  "cost": "~$100/mo additional",
  "team": "1 frontend, 1 backend"
}
```

#### Acceptance
- Citizen opens app → sees all complaints with live status → chats with worker → rates after resolution

---

### PHASE 4: Analytics & Admin Intelligence
**Bundle Name:** `civic-analytics`

#### What it delivers
- Department-wise resolution time metrics
- Hotspot maps (complaint density by ward/zone)
- Monthly trend reports (auto-generated PDF)
- Worker performance dashboard
- SLA breach alerts

#### Tech stack additions
- D3.js / Chart.js (visualizations)
- PDF generation (Puppeteer/PDFKit)
- Cron-based report scheduler
- Materialized views in PostgreSQL for fast aggregations

#### Independent bundle
```json
{
  "name": "civic-analytics",
  "depends_on": ["civic-core"],
  "new_services": ["analytics-service", "report-scheduler"],
  "new_infra": ["postgres-materialized-views"],
  "cost": "~$50/mo additional",
  "team": "1 full-stack developer"
}
```

#### Acceptance
- Admin opens dashboard → sees 30-day trends → clicks "Export" → gets PDF report → sees SLA breach alerts

---

### PHASE 5: Escalation & SLA Engine
**Bundle Name:** `civic-sla`

#### What it delivers
- Configurable SLA rules per complaint type
- Auto-escalation when SLA breached (supervisor notified)
- Expected resolution time displayed to citizen
- ML-based time prediction (from historical data)

#### Tech stack additions
- ML model (scikit-learn / TensorFlow for resolution time prediction)
- Cron-based SLA checker
- Notification escalation chain (Worker → Supervisor → HOD)

#### Independent bundle
```json
{
  "name": "civic-sla",
  "depends_on": ["civic-core", "civic-analytics"],
  "new_services": ["sla-service", "ml-predictor"],
  "cost": "~$100/mo additional (ML inference)",
  "team": "1 backend + 1 data scientist"
}
```

#### Acceptance
- Complaint unresolved for 48 hours → auto-escalated → supervisor gets alert → 72 hours → HOD alerted

---

### PHASE 6: Knowledge Graph & RAG
**Bundle Name:** `civic-knowledge`

#### What it delivers
- RAG-powered query: "Has this intersection had recurring drainage complaints?"
- Knowledge graph connecting complaints, locations, departments, resolution actions
- AI-suggested resolution actions based on similar past complaints
- Preventive maintenance recommendations

#### Tech stack additions
- Neo4j or custom graph layer on PostgreSQL (pgvector + recursive CTEs)
- LangChain RAG pipeline
- Qdrant for vector similarity
- Graph visualization (Cytoscape.js / D3)

#### Independent bundle
```json
{
  "name": "civic-knowledge",
  "depends_on": ["civic-core", "civic-ai", "civic-analytics"],
  "new_services": ["knowledge-service", "rag-pipeline"],
  "cost": "~$200/mo additional (graph DB + LLM tokens)",
  "team": "1 backend, 1 ML engineer"
}
```

#### Acceptance
- Admin asks "show me all drainage complaints at MG Road intersection" → system returns timeline, resolutions, department performance

---

### PHASE 7: WhatsApp & Multi-channel
**Bundle Name:** `civic-channels`

#### What it delivers
- WhatsApp bot for complaint reporting (photo + location + text)
- Voice call IVR for non-smartphone users
- Telegram bot (optional)
- Unified inbox across all channels

#### Tech stack additions
- Twilio WhatsApp API
- Twilio Voice / IVR
- Bot framework (Dialogflow / custom)

#### Independent bundle
```json
{
  "name": "civic-channels",
  "depends_on": ["civic-core", "civic-ai"],
  "new_services": ["whatsapp-bot", "ivr-service", "unified-inbox"],
  "cost": "~$300/mo (Twilio WhatsApp + Voice)",
  "team": "1 backend + 1 bot developer"
}
```

#### Acceptance
- Citizen sends photo + "water leak near bus stand" on WhatsApp → gets ticket → receives status updates on WhatsApp

---

### PHASE 8: IoT Integration (Advanced)
**Bundle Name:** `civic-iot`

#### What it delivers
- Smart bin fill-level sensors → auto-generate garbage complaint
- Water pressure sensors → auto-detect leaks
- Streetlight monitoring → auto-report outages
- Dashboard with real-time sensor map

#### Tech stack additions
- MQTT broker (EMQX / Mosquitto)
- IoT device firmware (ESP32/Arduino)
- InfluxDB (time-series sensor data)
- Grafana (sensor dashboards)

#### Independent bundle
```json
{
  "name": "civic-iot",
  "depends_on": ["civic-core"],
  "new_services": ["iot-ingestion-service", "sensor-mapper"],
  "new_infra": ["mqtt-broker", "influxdb", "grafana"],
  "cost": "~$500/mo (broker + DB + devices)",
  "team": "1 IoT engineer, 1 backend"
}
```

#### Acceptance
- Bin reaches 80% fill → auto-complaint created → sanitation dept alerted → bin emptied → status auto-updated via sensor

---

## 8. Implementation Dependencies

```
Phase 1 (civic-core)
    │
    ├── Phase 2 (civic-ai)
    │       │
    │       ├── Phase 7 (civic-channels)
    │       │
    │       └── Phase 6 (civic-knowledge)
    │               │
    │               └── Phase 4 (civic-analytics)
    │                       │
    │                       └── Phase 5 (civic-sla)
    │
    ├── Phase 3 (civic-tracking)
    │
    └── Phase 8 (civic-iot)
```

Each phase builds on earlier ones but can be deployed independently. A city could stop at Phase 3 and still have a functional system.

---

## 9. Success Metrics

| Metric | Target |
|--------|--------|
| Complaint submission time | ≤30 seconds |
| AI categorization accuracy | ≥90% |
| De-duplication detection rate | ≥85% |
| First response time | ≤4 hours |
| Average resolution time | ≤5 days (from 15+) |
| Citizen satisfaction rating | ≥4.0 / 5.0 |
| Monthly active users | ≥10,000 per 1M population |
| SMS delivery success rate | ≥99% |

---

## 10. Risks & Mitigations

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|------------|
| **Low AI accuracy initially** | High | Medium | Start with manual category fallback; improve with labeled data |
| **Citizen low tech adoption** | Medium | High | Phase 7: WhatsApp + SMS + IVR for non-app users |
| **Municipal resistance to change** | High | Medium | Co-design with dept heads; show quick wins in Phase 1 |
| **Data privacy concerns** | Medium | High | Anonymize public dashboards; citizen data access controls |
| **LLM API costs at scale** | Low | Medium | Fallback to smaller local models + caching for common queries |

---

## 11. Open Questions

- Should complaints be publicly visible? (Transparency vs privacy tradeoff)
- What escalation SLA durations per complaint type?
- Should citizens be allowed to comment on others' complaints?
- Which city/ward for pilot launch?
- Budget per phase?

---

## 12. Competitive Landscape

| Product | App | SMS | AI | De-dupe | Analytics | Open Source |
|---------|-----|-----|----|---------|-----------|-------------|
| FixMyStreet | ✅ | ❌ | ❌ | ❌ | ✅ | ✅ |
| CitySourced | ✅ | ❌ | ❌ | ❌ | ✅ | ❌ |
| SeeClickFix | ✅ | ❌ | ❌ | ❌ | ✅ | ❌ |
| IChangeMyCity | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| **This project** | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (planned) |
