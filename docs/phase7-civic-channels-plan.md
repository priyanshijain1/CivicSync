# Phase 7: WhatsApp & Multi-channel — `civic-channels`

## Project Overview

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks). This phase expands reporting channels to include WhatsApp and voice IVR, making the platform accessible to citizens who don't use the mobile app.

**Business Problem:** Not all citizens use smartphones or apps. In many cities, WhatsApp is the dominant communication channel. Elderly citizens and those without data plans need voice-based reporting. The municipality currently handles complaints via phone calls, which are labor-intensive and lack tracking.

---

## What This Phase Delivers

Phase 7 adds WhatsApp bot and voice IVR channels for complaint reporting, plus a unified inbox that aggregates complaints from all channels (app, SMS, WhatsApp, voice).

### Features
- WhatsApp bot for complaint reporting (photo + location + text)
- Voice call IVR for non-smartphone users (dial a number, speak complaint)
- Multi-language voice prompts (English + regional language)
- Unified inbox across all channels for department workers
- Auto-categorization via Phase 2 AI for all new channels
- Consistent ticket ID across all channels

### Pre-requisite
- Phase 1 (civic-core) for base complaint pipeline
- Phase 2 (civic-ai) for auto-categorization

---

## Full Tech Stack (Phase 7 Only)

| Component | Technology | Purpose |
|-----------|-----------|---------|
| WhatsApp Bot | Twilio WhatsApp API + Node.js | Inbound/outbound WhatsApp messaging |
| IVR System | Twilio Voice + Twilio Studio / Custom | Voice call handling |
| Speech Recognition | Twilio Speech Recognition / Google STT | Convert voice to text |
| Bot Framework | Node.js + Dialogflow / LangChain | Conversation management |
| Unified Inbox | React (Phase 1 dashboard extended) | Multi-channel complaint view |
| AI Service | Phase 2 (shared) | Categorize WhatsApp/voice complaints |
| PostgreSQL | Phase 1 DB (shared) | Store channel metadata + transcripts |

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│                 Multi-Channel Layer                   │
│                                                       │
│  ┌──────────────┐  ┌──────────────┐  ┌────────────┐ │
│  │  WhatsApp    │  │  Voice IVR   │  │  SMS       │ │
│  │  Bot        │  │  System      │  │  (Phase 2) │ │
│  │              │  │              │  │            │ │
│  │  Twilio API  │  │  Twilio Voice│  │  Twilio    │ │
│  │  Webhooks    │  │  + TwiML    │  │  Messaging │ │
│  └──────┬───────┘  └──────┬───────┘  └──────┬─────┘ │
└─────────┼─────────────────┼──────────────────┼───────┘
          │                 │                  │
┌─────────▼─────────────────▼──────────────────▼───────┐
│              Channel Router Service                    │
│                                                       │
│  1. Receive message from any channel                  │
│  2. Extract: text, media, location, phone             │
│  3. Detect: is this a new complaint or status check?  │
│  4. Route to: complaint creation, status lookup, etc. │
│  5. Call Phase 2 AI for categorization                │
│  6. Create complaint or return info                   │
│  7. Send response back through same channel           │
└──────────────────────┬────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│              Unified Inbox Dashboard                   │
│                                                       │
│  ┌──────────────────────────────────────────────┐    │
│  │  Filter: [All Channels] [Today] [Open]       │    │
│  ├──────────────────────────────────────────────┤    │
│  │  📱 App - Pothole on Main St - 2 min ago    │    │
│  │  💬 WhatsApp - Streetlight not working - 5m  │    │
│  │  📞 Voice - Water leak - 10 min ago          │    │
│  │  ✉️ SMS - Garbage pickup - 1 hour ago        │    │
│  └──────────────────────────────────────────────┘    │
└──────────────────────────────────────────────────────┘
```

---

## Data Models (Additions)

### ChannelMessage
```json
{
  "id": "uuid",
  "channel": "enum: whatsapp | voice | sms | app",
  "channel_message_id": "string (Twilio/WhatsApp message ID)",
  "from_phone": "string",
  "from_name": "string (nullable, WhatsApp profile name)",
  "message_type": "enum: text | image | voice_recording | location",
  "content": "text (transcribed text for voice)",
  "media_urls": "string[] (nullable)",
  "media_types": "string[] (nullable)",
  "location": "geography(Point, 4326) (nullable)",
  "complaint_id": "uuid (nullable, FK if complaint created)",
  "processed": "boolean",
  "error": "text (nullable)",
  "created_at": "timestamp"
}
```

### IVRSession
```json
{
  "id": "uuid",
  "call_sid": "string (Twilio call SID)",
  "from_phone": "string",
  "call_status": "enum: initiated | in_progress | completed | failed | no_input",
  "current_step": "string (greeting, category, description, location, confirmation)",
  "transcript": "text (full conversation transcript)",
  "complaint_id": "uuid (nullable, FK)",
  "language": "string (en/hi)",
  "duration_seconds": "integer",
  "created_at": "timestamp"
}
```

### UnifiedNotification
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK)",
  "channel": "enum: whatsapp | sms | voice | push",
  "recipient": "string (phone or device token)",
  "template": "string (status_update, new_message, etc.)",
  "template_data": "jsonb",
  "sent_at": "timestamp",
  "delivered_at": "timestamp (nullable)",
  "read_at": "timestamp (nullable)",
  "failed_reason": "text (nullable)"
}
```

---

## API Endpoints (Additions)

### WhatsApp
| Method | Path | Description |
|--------|------|-------------|
| POST | /api/channels/whatsapp/inbound | Twilio WhatsApp webhook |
| POST | /api/channels/whatsapp/status | Delivery status callback |

### Voice IVR
| Method | Path | Description |
|--------|------|-------------|
| POST | /api/channels/voice/incoming | Twilio Voice webhook (incoming call) |
| POST | /api/channels/voice/gather | Twilio <Gather> callback for speech input |
| POST | /api/channels/voice/status | Call status callback |

### Unified Inbox
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/channels/inbox | Get all channel messages (paginated, filterable) |
| GET | /api/channels/inbox/:id | Get single message detail |
| GET | /api/channels/inbox/stats | Volume by channel today/this week |

---

## Implementation Plan

### Step 1: WhatsApp Bot
- Set up Twilio WhatsApp Business API (requires WhatsApp Business Account)
- Configure webhook endpoint for incoming messages
- Message handling flow:
  1. User sends message to WhatsApp number
  2. Webhook receives: text, image, location, or combination
  3. Channel Router Service processes message
  4. If complaint: extract location (from text or shared location), extract description, call AI categorization
  5. Auto-reply with ticket ID or duplicate info
  6. If status check: "Check status of CMP-2026-0042" → look up and reply with current status
- Outbound: send complaint status updates via WhatsApp template messages

### Step 2: WhatsApp Conversation Flow
```
User: *sends photo of pothole*
Bot: "Thank you! I received your photo. 
      Please describe the issue and location."
User: "Deep pothole near the bus stop on Main Road"
Bot: "Thanks! I found this as 'Pothole' issue.
      Category: Roads
      Location: Main Road Bus Stop
      
      Confirm? (Yes / No / Edit)"
User: "Yes"
Bot: "Your complaint has been registered!
      Ticket ID: CMP-2026-0891
      Expected resolution: Within 48 hours

      You'll receive updates here. 
      Type STATUS CMP-2026-0891 to check anytime."
```

### Step 3: WhatsApp Template Messages
- Register WhatsApp message templates for:
  - `complaint_received` - acknowledgment with ticket ID
  - `status_update` - when complaint status changes
  - `resolution_confirmation` - ask for rating
  - `escalation_notice` - when complaint is escalated
- Templates must be approved by WhatsApp (plan ahead)

### Step 4: Voice IVR
- Set up Twilio phone number with voice webhook
- IVR flow (TwiML):

```
Welcome message (bilingual):
  "Welcome to [City] Complaint Line. 
   Press 1 for English, 2 for Hindi"
   
Step 1 - Category:
  "Tell me the type of issue. 
   For example: pothole, streetlight, garbage, or water leak"
   (Speech-to-text via Twilio's <Gather input="speech">)

Step 2 - Description:
  "Please describe the issue in detail"

Step 3 - Location:
  "Where is this located? Tell me the street name or landmark"

Step 4 - Confirmation:
  "I understood: [summary]. Is this correct? Say yes to submit, 
   or no to restart."

Step 5 - Completion:
  "Your complaint has been registered. 
   Your ticket number is CMP-2026-XXXX. 
   You will receive SMS updates on this number. Goodbye."
```

- Handle edge cases: no input (timeout → retry), unclear speech, hangup mid-flow
- Transcribe speech via Twilio's built-in STT or Google Cloud Speech-to-Text
- Store full IVR session transcript for audit

### Step 5: Channel Router Service
- Single unified handler that:
  1. Normalizes input from any channel into standard format (text, media, location, phone)
  2. Classifies intent: new_complaint vs status_check vs other
  3. Routes to appropriate handler
  4. Ensures return response goes through same channel
- Intent classification using simple keyword matching (Phase 2 AI for complex cases)

### Step 6: Unified Inbox
- Extend department dashboard with channel filter
- Tab-based or filter-based view: all, app, SMS, WhatsApp, voice
- Each message shows: channel icon, phone/name, preview, timestamp, complaint link
- Click opens message detail: full transcript, media, linked complaint
- Workers can respond via same channel from the dashboard

### Step 7: Multi-channel Notification
- Extend notification service to support WhatsApp as delivery channel
- Preference: citizen receives updates on the channel they used to report
- WhatsApp: template messages (must pre-register templates)
- Voice: SMS fallback (can't proactively call)

---

## Testing Strategy

### Unit Tests
- WhatsApp webhook parser: various message formats (text, image, location, combinations)
- IVR TwiML generation: correct flow per language selection
- Channel router: correct intent classification
- Unified inbox: correct aggregation across channels

### Integration Tests
- Send WhatsApp message → complaint created → ticket ID returned
- Send duplicate via WhatsApp → duplicate info returned
- Call IVR → complete full flow → complaint created → ticket ID received via SMS
- IVR no-input → retry logic works → eventually routes to human
- Channel router handles: complaint, status check, unclear intent

### E2E Tests
- Citizen reports via WhatsApp with photo → receives updates on WhatsApp
- Citizen calls IVR → speaks complaint in Hindi → ticket created → gets SMS
- Worker sees complaint from all channels in unified inbox

---

## Acceptance Criteria

- [ ] Citizen sends "pothole near central market" on WhatsApp → receives ticket ID
- [ ] Citizen sends photo of garbage dump on WhatsApp → complaint created with correct category
- [ ] Citizen shares GPS location on WhatsApp → complaint pinned on map
- [ ] Citizen calls IVR → completes complaint in English → gets SMS with ticket ID
- [ ] Citizen calls IVR → completes complaint in Hindi → gets SMS with ticket ID
- [ ] IVR handles no-input (silence) → retries → routes to human operator after 3 attempts
- [ ] IVR handles unclear speech → asks for clarification
- [ ] Citizen checks status via WhatsApp "STATUS CMP-2026-0891" → gets current status
- [ ] Status updates sent via WhatsApp template messages
- [ ] Department dashboard shows unified inbox with channel icons
- [ ] Worker can filter inbox by channel
- [ ] Worker opens voice complaint → sees full transcript
- [ ] WhatsApp template messages render correctly with variables
