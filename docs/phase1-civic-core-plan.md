# Phase 1: Core Complaint Pipeline — `civic-core`

## Project Overview

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks) via a mobile app. Citizens receive real-time status updates via SMS. Municipal department workers manage complaints through a web dashboard. The system tracks complaints from submission through resolution with full audit trail.

**Business Problem:** Municipalities receive thousands of monthly complaints manually logged and forwarded, taking 2-5 days before action. 30-40% of complaints are lost or misrouted. Citizens have no visibility into complaint status.

---

## What This Phase Delivers

Phase 1 is the foundational MVP. It establishes the core complaint lifecycle without any AI features.

### Features
- Citizen mobile app to report complaints with photo + map pin
- Department worker web dashboard to view, assign, and update complaint status
- SMS notifications to citizens on status changes
- Complaint status machine: Received → Assigned → In-Progress → Resolved → Closed
- User authentication (citizen + worker roles)
- Basic complaint search by ticket ID
- Photo upload for complaint evidence

### What's NOT Included (deferred to later phases)
- AI auto-categorization
- De-duplication
- SMS-based complaint reporting
- Analytics dashboards
- Knowledge graph / RAG

---

## Full Tech Stack (Phase 1 Only)

| Component | Technology | Purpose |
|-----------|-----------|---------|
| Mobile App | React Native | Cross-platform citizen app (iOS + Android) |
| Admin Web | React 18 + Mapbox GL JS | Department worker dashboard |
| API Gateway | Express.js + Helmet + express-rate-limit | Auth, validation, rate limiting |
| Primary DB | PostgreSQL 15 + PostGIS | Transactional data, geo-spatial queries |
| Cache | Redis 7 | Session store, rate limit counters |
| SMS | Twilio | Status update notifications to citizens |
| Auth | JWT (jsonwebtoken + bcrypt) | User authentication and role management |
| File Storage | Local filesystem / S3-compatible (MinIO) | Complaint photo uploads |
| Map | Mapbox GL JS (web) / react-native-maps (mobile) | Location pinning on map |
| Deployment | Docker + Docker Compose | Containerized microservices |

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│                   Client Layer                        │
│  ┌──────────────────┐    ┌────────────────────────┐  │
│  │  React Native    │    │  React Web Dashboard  │  │
│  │  (Citizen App)   │    │  (Dept Workers)       │  │
│  │                  │    │                        │  │
│  │  - Report        │    │  - View complaints     │  │
│  │  - Track status  │    │  - Update status       │  │
│  │  - View history  │    │  - Upload resolution   │  │
│  └───────┬──────────┘    └───────────┬────────────┘  │
└──────────┼───────────────────────────┼───────────────┘
           │                           │
┌──────────▼───────────────────────────▼───────────────┐
│                 API Gateway (Express)                  │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────┐   │
│  │  JWT     │  │  Rate    │  │  Request         │   │
│  │  Auth    │  │  Limiter │  │  Validation      │   │
│  └──────────┘  └──────────┘  └──────────────────┘   │
└──────────────────────┬────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│                 Service Layer                          │
│                                                         │
│  ┌────────────────┐  ┌────────────────────────────┐   │
│  │ Complaint      │  │  Notification              │   │
│  │ Service        │  │  Service                   │   │
│  │                │  │                            │   │
│  │  - CRUD ops    │  │  - SMS via Twilio          │   │
│  │  - Status mgmt │  │  - Status change alerts    │   │
│  │  - Geo queries │  │  - Acknowledgment          │   │
│  └────────────────┘  └────────────────────────────┘   │
│                                                         │
│  ┌────────────────┐  ┌────────────────────────────┐   │
│  │ User Service   │  │  File Service              │   │
│  │                │  │                            │   │
│  │  - Register    │  │  - Photo upload            │   │
│  │  - Login       │  │  - Image validation        │   │
│  │  - Roles       │  │  - Thumbnail generation    │   │
│  └────────────────┘  └────────────────────────────┘   │
└────────┬───────────────────┬───────────────────────────┘
         │                   │
┌────────▼────────┐   ┌─────▼──────────────┐
│  PostgreSQL +   │   │  Redis             │
│  PostGIS        │   │                    │
│                 │   │  - Sessions        │
│  - users        │   │  - Rate limit      │
│  - complaints   │   │  - OTP cache       │
│  - departments  │   │                    │
│  - status_logs  │   │                    │
│  - geo data     │   │                    │
└─────────────────┘   └────────────────────┘
```

---

## Data Models

### User
```json
{
  "id": "uuid",
  "name": "string",
  "phone": "string (unique)",
  "email": "string (optional)",
  "password_hash": "string",
  "role": "enum: citizen | worker | admin",
  "department_id": "uuid (nullable, for workers)",
  "ward": "string (nullable)",
  "created_at": "timestamp",
  "updated_at": "timestamp"
}
```

### Complaint
```json
{
  "id": "uuid",
  "ticket_id": "string (human-readable, e.g. CMP-2026-0001)",
  "citizen_id": "uuid (FK to users)",
  "category": "string (manually selected: pothole, streetlight, garbage, water_leak, sewage, other)",
  "description": "text",
  "location": "geography(Point, 4326)",
  "address_string": "text (reverse-geocoded or manual)",
  "photo_urls": "string[]",
  "status": "enum: received | assigned | in_progress | resolved | closed",
  "assigned_to": "uuid (nullable, FK to users with role=worker)",
  "assigned_dept": "uuid (FK to departments)",
  "resolution_notes": "text (nullable)",
  "resolution_photo_urls": "string[] (nullable)",
  "expected_resolution_date": "date (nullable)",
  "citizen_rating": "integer 1-5 (nullable)",
  "resolved_at": "timestamp (nullable)",
  "closed_at": "timestamp (nullable)",
  "created_at": "timestamp",
  "updated_at": "timestamp"
}
```

### Department
```json
{
  "id": "uuid",
  "name": "string (e.g. Roads, Water, Electricity, Sanitation)",
  "description": "text",
  "ward_coverage": "geometry[] (nullable, MultiPolygon)",
  "created_at": "timestamp"
}
```

### StatusLog (audit trail)
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK)",
  "from_status": "string (nullable)",
  "to_status": "string",
  "changed_by": "uuid (FK to users)",
  "notes": "text (nullable)",
  "created_at": "timestamp"
}
```

---

## API Endpoints

### Auth
| Method | Path | Description |
|--------|------|-------------|
| POST | /api/auth/register | Register citizen account |
| POST | /api/auth/login | Login, returns JWT |
| POST | /api/auth/verify-phone | Verify phone via OTP |
| GET | /api/auth/me | Get current user profile |

### Complaints
| Method | Path | Description |
|--------|------|-------------|
| POST | /api/complaints | File a new complaint |
| GET | /api/complaints | List complaints (filtered by role) |
| GET | /api/complaints/:id | Get single complaint detail |
| PATCH | /api/complaints/:id/status | Update status (worker/admin only) |
| POST | /api/complaints/:id/photos | Upload complaint photo |
| POST | /api/complaints/:id/resolution-photos | Upload resolution photo |
| POST | /api/complaints/:id/rate | Rate resolution (citizen only) |

### Departments
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/departments | List all departments |
| GET | /api/departments/:id/complaints | Get complaints for department |

### Users (admin)
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/users | List users |
| PATCH | /api/users/:id/role | Update user role |

---

## Implementation Plan

### Step 1: Project Scaffolding
- Initialize monorepo structure
- Set up Docker Compose with PostgreSQL + PostGIS + Redis
- Set up Express API Gateway with middleware pipeline
- Configure JWT auth middleware

### Step 2: Database Schema & Migrations
- Create migration files for all four tables
- Create PostGIS spatial index on complaint location
- Seed departments table
- Create database functions for ticket_id generation (CMP-YYYY-NNNN)

### Step 3: Auth Service
- POST /api/auth/register (validate phone, hash password, create user)
- POST /api/auth/login (validate credentials, return JWT with role)
- Phone OTP verification via Twilio Verify API
- Role-based middleware (citizen, worker, admin)

### Step 4: Complaint Service
- POST /api/complaints (validate input, geocode address if provided, save with status=received)
- GET /api/complaints (citizen sees own, worker sees assigned dept, admin sees all)
- GET /api/complaints/:id (full detail with status log)
- PATCH /api/complaints/:id/status (state machine validation, SMS notification trigger)
- POST /api/complaints/:id/rate (only allowed after resolved, once)

### Step 5: Notification Service
- Twilio SMS integration module
- Notification on: complaint received (ticket ID), status change, resolution
- Notification preference per user (SMS only in v1)

### Step 6: File Service
- Photo upload endpoint with validation (max 5 images, max 10MB each, JPEG/PNG)
- Thumbnail generation for list views
- Store on filesystem with S3-compatible structure for future migration

### Step 7: React Native Mobile App
- Phone + OTP login flow
- Home screen: "Report a Problem" CTA
- Report flow: select category → take/upload photo → drop pin on map → submit
- My Complaints list with status badges
- Complaint detail page with timeline
- Push notification setup (FCM/APNs for future)

### Step 8: React Web Dashboard
- Login page (same JWT auth)
- Dashboard: complaint queue with filters (status, department, date range)
- Complaint detail view with photo gallery, status log, map
- Status update controls (dropdown + notes)
- Department admin view for managing workers

### Step 9: Docker & Deployment
- Dockerfile for each service
- Docker Compose for local development
- Environment variable management (.env.example)
- Health check endpoints
- Basic logging (morgan + winston)

---

## Testing Strategy

### Unit Tests
- Auth service: registration validation, password hashing, JWT generation
- Complaint service: CRUD operations, status transitions, geo queries
- Each state machine transition is tested (invalid transitions return 400)

### Integration Tests
- Full complaint creation flow: POST → GET → PATCH status → verify SMS sent
- Auth flow: register → verify → login → access protected routes
- Role-based access: citizen cannot access admin endpoints

### E2E Tests
- Mobile app: report complaint → wait for SMS → check status on dashboard
- Web dashboard: login as worker → view queue → update status → verify citizen notification

---

## Acceptance Criteria

- [ ] Citizen registers via mobile app with phone + OTP
- [ ] Citizen files complaint with category, photo, and map pin in under 30 seconds
- [ ] Complaint appears in department dashboard within 5 seconds
- [ ] Worker can view complaint details, photos, and location on map
- [ ] Worker updates status (with valid transitions only)
- [ ] Citizen receives SMS on every status change
- [ ] Citizen views complaint history with timeline
- [ ] Citizen rates resolution (1-5 stars)
- [ ] Admin can add/manage departments and workers
- [ ] All APIs return proper validation errors for invalid input
- [ ] PostGIS spatial queries return correct nearby complaints
- [ ] Docker Compose brings up full stack with one command
