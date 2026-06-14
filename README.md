# Civic Complaint Resolution Platform

Citizens report issues (potholes, streetlights, garbage, water leaks) via mobile app, SMS, WhatsApp, or voice. AI auto-categorizes, de-duplicates, and routes to the correct municipal department. Real-time tracking, analytics, and IoT sensor integration.

## Architecture

```
docs/              -- PRD + phase-wise planning documents
services/          -- Backend microservices (Node.js/Express)
  api-gateway/      -- API gateway (auth, rate limiting, routing)
  complaint-service/-- Complaint CRUD, status management, geo queries
  notification-service/-- SMS (Twilio), push (FCM/APNs)
  user-service/     -- Registration, login, roles
  file-service/     -- Photo upload, thumbnail generation
apps/              -- Frontend applications
  mobile/           -- React Native citizen app
  web-admin/        -- React admin dashboard (dept workers + admins)
infra/             -- Docker, nginx, deployment configs
scripts/           -- Utility scripts
```

## Phases

| Phase | Bundle | Focus |
|-------|--------|-------|
| 1 | civic-core | App + dashboard + SMS basics |
| 2 | civic-ai | AI categorization + de-duplication |
| 3 | civic-tracking | Real-time WebSocket + chat + portal |
| 4 | civic-analytics | Dashboards + charts + PDF reports |
| 5 | civic-sla | SLA engine + escalation + ML prediction |
| 6 | civic-knowledge | Knowledge graph + RAG |
| 7 | civic-channels | WhatsApp bot + voice IVR |
| 8 | civic-iot | Smart bin/water/streetlight sensors |

## Quick Start

```bash
# Copy env and configure
cp .env.example .env

# Start infrastructure
docker compose -f infra/docker-compose.yml up -d

# Start services (see each service's README)
cd services/api-gateway && npm install && npm run dev
```

See `docs/phase1-civic-core-plan.md` for getting started.
