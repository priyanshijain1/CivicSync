# Phase 3: Citizen Portal & Real-time Tracking — `civic-tracking`

## Project Overview

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks) via a mobile app or SMS. Citizens receive real-time status updates via SMS/push notification. Municipal department workers manage complaints through a web dashboard.

**Business Problem:** Citizens have no visibility into complaint status after submission. They must call or visit the municipality to check progress. This creates frustration and increases operator call volume.

---

## What This Phase Delivers

Phase 3 adds a full citizen portal with real-time tracking, live updates via WebSocket, in-app chat with department workers, and a rating system.

### Features
- Full citizen web portal (all complaints, status, history in one place)
- Real-time WebSocket updates pushed live to citizen's browser/app
- In-app chat between citizen and assigned department worker
- Rating/review system after complaint resolution
- Push notifications (mobile) for status changes
- Complaint timeline visualization

### Pre-requisite
- Phase 1 (civic-core) must be deployed — this phase extends the existing API and mobile app

---

## Full Tech Stack (Phase 3 Only)

| Component | Technology | Purpose |
|-----------|-----------|---------|
| Citizen Web Portal | React 18 + Vite | Web-based dashboard for citizens |
| Real-time Server | Socket.io (Node.js) | WebSocket server for live updates |
| Chat Service | Node.js + Socket.io rooms | In-app messaging |
| Chat History | MongoDB (or PostgreSQL JSONB) | Message persistence |
| Push Notifications | Firebase Cloud Messaging (FCM) + APNs | Mobile push alerts |
| Mobile App Update | React Native (Phase 1 app extended) | New screens for portal + chat |
| API Gateway | Express (Phase 1, extended) | New chat + notification routes |
| PostgreSQL | Phase 1 DB (shared) | Ratings, notification preferences |

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│                   Client Layer                        │
│                                                       │
│  ┌────────────────────┐   ┌──────────────────────┐  │
│  │  React Native App  │   │  Citizen Web Portal  │  │
│  │  (Existing + New)  │   │  (New)               │  │
│  │                    │   │                      │  │
│  │  - Portal screen   │   │  - Full dashboard    │  │
│  │  - Chat screen     │   │  - Complaint detail  │  │
│  │  - Push notif      │   │  - Chat interface    │  │
│  └────────┬───────────┘   └──────────┬───────────┘  │
└───────────┼──────────────────────────┼──────────────┘
            │                          │
┌───────────▼──────────────────────────▼──────────────┐
│              API Gateway (Extended)                  │
│  New routes: /api/chat/*, /api/portal/*             │
└───────────┬──────────────────────────┬──────────────┘
            │                          │
┌───────────▼──────────┐   ┌──────────▼──────────────┐
│  WebSocket Server    │   │  Chat Service            │
│  (Socket.io)         │   │                         │
│                      │   │  - Room management       │
│  - Status broadcasts │   │  - Message persistence   │
│  - Live updates      │   │  - Read receipts         │
│  - Connection mgmt   │   │  - Typing indicators     │
│  - Room per complaint│   │  - File/image sharing    │
└───────────┬──────────┘   └──────────┬──────────────┘
            │                          │
┌───────────▼──────────────────────────▼──────────────┐
│                 Data Layer                            │
│                                                       │
│  ┌────────────────────┐   ┌──────────────────────┐  │
│  │  PostgreSQL        │   │  MongoDB (optional)   │  │
│  │  (Phase 1)         │   │                       │  │
│  │                    │   │  - Chat messages      │  │
│  │  - ratings         │   │  - Attachments        │  │
│  │  - notif prefs     │   │                       │  │
│  │  - chat rooms      │   │                       │  │
│  └────────────────────┘   └──────────────────────┘  │
│                                                       │
│  ┌────────────────────────────────────────────┐      │
│  │  Redis (Phase 1, extended)                 │      │
│  │  - Socket.io adapter (scaling)             │      │
│  │  - Online presence                         │      │
│  └────────────────────────────────────────────┘      │
└──────────────────────────────────────────────────────┘
```

---

## Data Models (Additions)

### ChatMessage
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK)",
  "sender_id": "uuid (FK to users)",
  "sender_role": "enum: citizen | worker | admin",
  "message_type": "enum: text | image | file | system",
  "content": "text",
  "file_url": "string (nullable)",
  "read_at": "timestamp (nullable)",
  "created_at": "timestamp"
}
```

### ChatRoom
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK, unique)",
  "participant_ids": "uuid[]",
  "last_message_at": "timestamp",
  "last_message_preview": "text",
  "created_at": "timestamp"
}
```

### CitizenRating
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK, unique per complaint)",
  "citizen_id": "uuid (FK)",
  "rating": "integer 1-5",
  "review_text": "text (nullable)",
  "response_time_rating": "integer 1-5 (nullable)",
  "resolution_quality_rating": "integer 1-5 (nullable)",
  "created_at": "timestamp"
}
```

### NotificationPreference
```json
{
  "id": "uuid",
  "user_id": "uuid (FK, unique per user)",
  "sms_enabled": "boolean (default: true)",
  "push_enabled": "boolean (default: true)",
  "email_enabled": "boolean (default: false)",
  "fcm_token": "string (nullable)",
  "apns_token": "string (nullable)",
  "created_at": "timestamp",
  "updated_at": "timestamp"
}
```

---

## API Endpoints (Additions)

### Portal
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/portal/dashboard | Citizen's complaint summary (counts by status) |
| GET | /api/portal/complaints | Citizen's full complaint list with pagination |
| GET | /api/portal/complaints/:id | Citizen's complaint detail with timeline |

### Chat
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/chat/:complaintId | Get chat room and messages for a complaint |
| POST | /api/chat/:complaintId/message | Send a message |
| PATCH | /api/chat/messages/:id/read | Mark message as read |
| GET | /api/chat/unread-count | Get unread message count for user |

### Ratings
| Method | Path | Description |
|--------|------|-------------|
| POST | /api/ratings | Submit rating for resolved complaint |
| GET | /api/ratings/my | Get citizen's rating history |
| GET | /api/ratings/department/:deptId | Aggregate ratings for department (admin) |

### Notifications
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/notifications/preferences | Get notification preferences |
| PATCH | /api/notifications/preferences | Update notification preferences |
| POST | /api/notifications/register-device | Register FCM/APNs token |

---

## WebSocket Events

### Client → Server
| Event | Payload | Description |
|-------|---------|-------------|
| `join_complaint` | `{ complaintId }` | Subscribe to complaint updates |
| `leave_complaint` | `{ complaintId }` | Unsubscribe |
| `chat:send` | `{ complaintId, message, type, file? }` | Send chat message |
| `chat:typing` | `{ complaintId, isTyping }` | Typing indicator |
| `chat:read` | `{ messageIds[] }` | Mark messages as read |

### Server → Client
| Event | Payload | Description |
|-------|---------|-------------|
| `complaint:status_update` | `{ complaintId, oldStatus, newStatus, updatedBy, timestamp }` | Status changed |
| `complaint:assigned` | `{ complaintId, workerName, department }` | Complaint assigned |
| `complaint:resolved` | `{ complaintId, resolutionNotes }` | Complaint resolved |
| `chat:message` | `{ complaintId, message, sender, timestamp }` | New chat message |
| `chat:typing` | `{ complaintId, userId, isTyping }` | Someone typing |
| `chat:read_receipt` | `{ complaintId, userId, readUpTo }` | Messages read |
| `notification:new` | `{ type, title, body, data }` | Push notification payload |

---

## Implementation Plan

### Step 1: WebSocket Server
- Set up Socket.io server with Redis adapter (for horizontal scaling)
- JWT-based authentication on connection handshake
- Room management: each complaint has a room; participants auto-join
- Broadcast complaint status changes to room members

### Step 2: Chat Service
- Create ChatRoom on complaint assignment (or first message)
- Message persistence: store in MongoDB or PostgreSQL
- File/image sharing: upload to file service, send URL in message
- Read receipts: track last read message per user per room
- Typing indicators with debounce (stop after 2s of no typing)

### Step 3: Citizen Web Portal
- React SPA built with Vite
- Dashboard: cards showing counts (Open, In Progress, Resolved, All)
- Complaint list: sortable, filterable table with status badges
- Complaint detail: full info, photo gallery, Mapbox map, timeline
- Chat interface: integrated into complaint detail page
- Rating modal: appears after complaint is resolved

### Step 4: Mobile App Updates
- Add portal/home screen redesign with dashboard
- Add chat screen (WebSocket connection management)
- Add push notification handling (FCM for Android, APNs for iOS)
- Add deep linking from notification to specific complaint

### Step 5: Rating System
- Citizen receives push/SMS when complaint is resolved with link to rate
- Rating form: overall rating + optional text review + sub-ratings
- Prevent multiple ratings on same complaint
- Aggregate display on worker/admin dashboards

### Step 6: Push Notifications
- FCM + APNs integration in notification service
- Send push on: complaint received, status change, new chat message
- Register device tokens on app first launch
- Handle token refresh

---

## Testing Strategy

### Unit Tests
- WebSocket event handling: join/leave room, message broadcast
- Chat message persistence and retrieval
- Read receipt logic
- Rating validation (prevent duplicates, range checks)

### Integration Tests
- Connect WebSocket → join room → receive status update
- Send chat message → receive via WebSocket → verify stored in DB
- Submit rating → verify aggregate updated
- Register device token → send notification → verify delivery

### E2E Tests
- Citizen reports complaint → receives push notification → opens chat with worker
- Worker updates status → citizen sees live update on portal
- Citizen rates complaint → rating appears in admin dashboard

---

## Acceptance Criteria

- [ ] Citizen opens web portal → sees all complaints with live status badges
- [ ] Worker updates status → citizen sees change in real-time (no refresh needed)
- [ ] Citizen opens complaint detail → sees timeline of all status changes with timestamps
- [ ] Citizen sends message in chat → worker receives in real-time
- [ ] Worker replies → citizen receives message + push notification
- [ ] Chat history persists across sessions
- [ ] Read receipts show which messages have been seen
- [ ] Citizen rates resolved complaint (1-5 stars) with optional review
- [ ] Citizen cannot rate same complaint twice
- [ ] Push notification sent on every status change
- [ ] Citizen can toggle notification preferences (SMS/push)
- [ ] WebSocket reconnects automatically on connection loss
- [ ] Typing indicator appears/disappears naturally
