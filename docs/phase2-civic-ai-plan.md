# Phase 2: AI Categorization & De-duplication — `civic-ai`

## Project Overview

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks) via a mobile app or SMS. AI auto-categorizes, de-duplicates, and routes complaints to the correct municipal department. Citizens receive real-time status updates via SMS/push notification.

**Business Problem:** Operators manually categorize and de-duplicate thousands of complaints daily. 25% of operator time is spent identifying duplicates. Manual categorization causes 30-40% misrouting.

---

## What This Phase Delivers

Phase 2 adds AI-powered intelligence on top of the core complaint pipeline. It eliminates manual categorization and duplicate detection.

### Features
- LLM-based auto-categorization of complaint text/description into department
- Semantic + geo-proximity de-duplication against open complaints
- 90%+ categorization accuracy target
- 85%+ duplicate detection rate target
- Auto-routing to correct department
- SMS-based complaint reporting (text to shortcode)
- Photo-based categorization (basic CNN model)

### Pre-requisite
- Phase 1 (civic-core) must be deployed — this phase connects to its PostgreSQL database and API

---

## Full Tech Stack (Phase 2 Only)

| Component | Technology | Purpose |
|-----------|-----------|---------|
| AI Service | Node.js + LangChain.js | LLM orchestration, prompt management |
| LLM | OpenAI GPT-4o-mini / local Llama 3 (via Ollama) | Text categorization |
| Vector DB | Qdrant | Semantic similarity search for de-duplication |
| Embedding Model | OpenAI text-embedding-3-small / sentence-transformers (local) | Generate text embeddings |
| SMS Ingress | Twilio Messaging API | Receive complaint reports via SMS |
| Image Classifier | TensorFlow.js + MobileNet (fine-tuned) | Photo-based category detection |
| Express API | Phase 1 API Gateway extended | New AI endpoints |
| PostgreSQL + PostGIS | Phase 1 DB (shared) | Read/write complaint data |
| Redis | Phase 1 cache | Embedding cache, rate limits |

---

## Architecture

```
                           ┌──────────────────┐
                           │   SMS Ingress     │
                           │  (Twilio → Webhook)│
                           └────────┬─────────┘
                                    │
┌──────────────────────────────────┐│──────────────────────┐
│  Mobile App / Dashboard          ││                      │
│  (Submit complaint)              ││                      │
└──────────────┬───────────────────┘│                      │
               │                    │                      │
┌──────────────▼────────────────────▼──────────────────┐
│                 API Gateway (Extended)                 │
│  New routes: /api/ai/*                                 │
└──────────────────────┬────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│                   AI Service                           │
│                                                         │
│  ┌─────────────────────┐   ┌────────────────────────┐ │
│  │  Categorizer Module  │   │  De-duplicator Module  │ │
│  │                      │   │                        │ │
│  │  1. Extract text     │   │  1. Generate embedding │ │
│  │  2. LLM classify     │   │  2. Qdrant similarity  │ │
│  │  3. Confidence score │   │  3. Geo proximity check│ │
│  │  4. Return category  │   │  4. Score fusion       │ │
│  └──────────┬───────────┘   └───────────┬────────────┘ │
│             │                           │              │
│  ┌──────────▼───────────────────────────▼────────────┐ │
│  │  Photo Classifier Module                          │ │
│  │  1. Resize & normalize image                      │ │
│  │  2. MobileNet inference                            │ │
│  │  3. Map output to complaint category               │ │
│  └──────────────────────┬────────────────────────────┘ │
└─────────────────────────┼──────────────────────────────┘
                          │
┌─────────────────────────▼──────────────────────────────┐
│                       Qdrant                            │
│  Collections:                                           │
│  - complaint_embeddings (text + geo metadata)           │
│  - category_templates (few-shot examples)               │
└─────────────────────────────────────────────────────────┘
```

---

## Data Models (Additions to Phase 1)

### AI Classification Log
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK to complaints)",
  "input_text": "text (what was classified)",
  "predicted_category": "string",
  "predicted_department_id": "uuid",
  "confidence": "float 0-1",
  "model_used": "string (e.g. gpt-4o-mini, mobilenet)",
  "latency_ms": "integer",
  "was_accepted": "boolean (was human override?)",
  "created_at": "timestamp"
}
```

### Deduplication Match
```json
{
  "id": "uuid",
  "source_complaint_id": "uuid (the new complaint)",
  "matched_complaint_id": "uuid (the existing complaint)",
  "semantic_score": "float 0-1",
  "geo_score": "float 0-1 (based on distance)",
  "combined_score": "float 0-1",
  "threshold_met": "boolean",
  "created_at": "timestamp"
}
```

### SMS Inbound Messages
```json
{
  "id": "uuid",
  "from_phone": "string",
  "message_body": "text",
  "media_urls": "string[] (nullable, MMS images)",
  "parsed_category": "string (nullable)",
  "parsed_location": "string (nullable)",
  "matched_complaint_id": "uuid (nullable, if duplicate)",
  "created_complaint_id": "uuid (nullable, if new)",
  "processed": "boolean",
  "created_at": "timestamp"
}
```

---

## API Endpoints (Additions)

| Method | Path | Description |
|--------|------|-------------|
| POST | /api/ai/categorize | Categorize complaint text (returns category + dept + confidence) |
| POST | /api/ai/deduplicate | Check complaint against existing open complaints |
| POST | /api/ai/classify-photo | Classify complaint type from photo |
| POST | /api/sms/inbound | Twilio webhook for incoming SMS |
| GET | /api/ai/logs | View AI classification logs (admin) |
| GET | /api/ai/accuracy | Classification accuracy metrics (admin) |

---

## Implementation Plan

### Step 1: AI Service Scaffolding
- Create new `ai-service` Node.js microservice
- Set up LangChain.js with OpenAI provider
- Set up Qdrant client connection
- Set up TensorFlow.js for image classification

### Step 2: Categorization Module
- Design prompt template for complaint categorization:

```
You are a municipal complaint categorizer for [City Name].
Given a citizen complaint, classify it into exactly one category
and assign it to the correct department.

Categories: pothole, streetlight, garbage, water_leak, sewage, 
encroachment, noise_complaint, stray_animals, tree_fall, other

Departments: Roads, Electricity, Sanitation, Water Supply, 
Sewage Board, Anti-encroachment, Police, Animal Control, Parks

Complaint: {{description}}

Return JSON: { "category": "...", "department": "...", 
"confidence": 0.0-1.0, "reasoning": "..." }
```

- Implement confidence scoring (LLM self-assessment + test-time augmentation)
- Implement fallback: if confidence < 0.6, mark for human review

### Step 3: Embedding Generation
- Generate embeddings for all new complaints using OpenAI/text-embedding-3-small
- Store in Qdrant with payload: complaint_id, category, location (lat/lng), status, created_at
- Implement batch backfill for existing complaints

### Step 4: De-duplication Module
- On new complaint submission:
  1. Generate embedding of complaint text
  2. Search Qdrant for similar open complaints (cosine similarity > 0.85)
  3. For matches, compute geo distance (ST_DWithin in PostGIS, 100m radius)
  4. Combined score = 0.6 * semantic + 0.4 * geo_proximity
  5. If combined > threshold (0.75), mark as duplicate
  6. Return existing ticket ID to citizen
- Store de-duplication match record for audit

### Step 5: SMS Ingress
- Set up Twilio phone number with webhook pointing to POST /api/sms/inbound
- Parse incoming SMS body for complaint description
- Run through AI categorization
- Extract location from text (optional: keyword matching for known landmarks)
- Create complaint or return duplicate info
- Reply via SMS with ticket ID

### Step 6: Photo Classification
- Fine-tune MobileNet on local complaint photo dataset (pothole vs streetlight vs garbage vs water leak)
- Or use zero-shot classification with CLIP
- Return predicted category + confidence
- Feed into categorization module as additional context

### Step 7: Feedback Loop & Accuracy Tracking
- Log every classification with confidence + whether human overrode it
- Track confusion matrix per category
- Implement periodic re-evaluation against labeled test set
- Flag low-confidence categories for prompt improvement

---

## Prompt & Model Management

### System Prompt (v1)
```
You are CIVIC-AI, a municipal complaint classification system.

RULES:
1. Classify ONLY into the predefined categories
2. Assign to the correct department
3. If unsure, set confidence < 0.6
4. Be conservative: better to flag for review than misclassify
5. Consider location context (ward boundaries)
6. Ignore emotional language, focus on factual description

CATEGORIES WITH KEYWORDS:
- pothole: hole, crack, broken road, damage road
- streetlight: light not working, dark street, broken lamp
- garbage: trash, waste, dumping, bin full, litter
- water_leak: pipe burst, water flowing, leak
- sewage: drain blocked, sewer, bad smell, overflowing
- encroachment: illegal construction, footpath blocked
- noise_complaint: loud music, construction noise, party
- stray_animals: dogs, cows, animals on road
- tree_fall: tree fallen, branch broken
- other: anything not matching above
```

### Few-shot Examples (stored in Qdrant + injected into prompt)
- 3-5 examples per category with known correct classifications
- Retrieved based on embedding similarity to user query

---

## Testing Strategy

### Unit Tests
- Categorization: mock LLM, verify prompt construction + response parsing
- De-duplication: mock Qdrant, verify scoring algorithm
- SMS parsing: various message formats, edge cases
- Photo classification: test images for each category

### Integration Tests
- Submit complaint → verify category + department assigned
- Submit duplicate complaint → verify duplicate returned
- Send SMS → verify complaint created via webhook
- Upload photo → verify category detected

### Evaluation Tests
- Holdout test set of 500 labeled complaints
- Measure: accuracy, precision, recall, F1 per category
- Target: overall accuracy ≥ 90%, per-category ≥ 80%

---

## Acceptance Criteria

- [ ] Citizen text "pothole near central market" → auto-categorized as Roads → ticket created
- [ ] Citizen text "light not working on park street" → auto-categorized as Electricity
- [ ] Second report of same pothole within 100m → returns "This issue is already reported (Ticket CMP-2026-0042)"
- [ ] Photo of pothole → classifier returns category = pothole with >80% confidence
- [ ] AI confidence < 0.6 → complaint flagged for human review
- [ ] Classification log stores every prediction for audit
- [ ] Accuracy dashboard shows current performance metrics
- [ ] SMS inbound creates complaint with correct category
- [ ] SMS reply sends ticket ID back to citizen
- [ ] Fallback to manual category selection if AI service is down
