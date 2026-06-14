# Phase 5: Escalation & SLA Engine — `civic-sla`

## Project Overview

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks). This phase adds automated service-level agreement (SLA) enforcement and escalation procedures to ensure complaints are resolved within defined timeframes.

**Business Problem:** Without SLAs, complaints languish for weeks with no accountability. Department heads have no visibility into pending items. Citizens lose trust when complaints go unresolved.

---

## What This Phase Delivers

Phase 5 adds configurable SLA rules per complaint type, automated escalation when deadlines are missed, ML-based resolution time prediction, and transparency for citizens on expected resolution dates.

### Features
- Configurable SLA rules per complaint category + severity
- Auto-escalation when SLA is breached (Worker → Supervisor → HOD)
- Expected resolution time displayed to citizen at submission
- ML model to predict resolution time from historical data
- SLA breach dashboard for administrators
- Escalation audit trail

### Pre-requisite
- Phase 1 (civic-core) for base complaint data
- Phase 4 (civic-analytics) for historical data needed to train ML model

---

## Full Tech Stack (Phase 5 Only)

| Component | Technology | Purpose |
|-----------|-----------|---------|
| SLA Service | Node.js (Express) | SLA rule engine, escalation manager |
| ML Predictor | Python + scikit-learn / TensorFlow | Resolution time prediction |
| ML Serving | ONNX Runtime / TensorFlow Serving | Model inference API |
| Scheduler | node-cron + Bull (Redis queue) | Periodic SLA check |
| Notification | Phase 1 Notification Service (extended) | Escalation alerts |
| PostgreSQL | Phase 1 DB (extended) | SLA rules, escalation logs, predictions |
| Redis | Phase 1 cache | Job queue for SLA checks |

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│              SLA Rule Engine                          │
│                                                       │
│  1. Cron job fires every 15 minutes                   │
│  2. Query open complaints where deadline passed       │
│  3. Check current escalation level                    │
│  4. If not yet escalated → trigger escalation         │
│  5. If already escalated at level N → notify next     │
│  6. Log escalation event                              │
└──────────────────────┬────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│            Escalation Chain                            │
│                                                       │
│  Level 0: Assigned Worker                             │
│     │  SLA at 100% → notify worker                    │
│     ▼                                                 │
│  Level 1: Department Supervisor                       │
│     │  SLA at 150% → notify supervisor                │
│     ▼                                                 │
│  Level 2: Department Head                             │
│     │  SLA at 200% → notify HOD                       │
│     ▼                                                 │
│  Level 3: Municipal Commissioner                      │
│        SLA at 300% → notify commissioner              │
└───────────────────────────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│              ML Prediction Service                     │
│                                                       │
│  ┌─────────────────────┐  ┌────────────────────────┐ │
│  │  Feature Pipeline   │  │  Inference API          │ │
│  │                     │  │                        │ │
│  │  - Category         │  │  Input: complaint data  │ │
│  │  - Department       │  │  Output: predicted hrs  │ │
│  │  - Day of week      │  │  + confidence interval  │ │
│  │  - Month            │  │                        │ │
│  │  - Location (ward)  │  │                        │ │
│  │  - Worker load      │  │                        │ │
│  │  - Historical avg   │  │                        │ │
│  └─────────────────────┘  └────────────────────────┘ │
└───────────────────────────────────────────────────────┘
```

---

## Data Models (Additions)

### SLARule
```json
{
  "id": "uuid",
  "category": "string (complaint category)",
  "department_id": "uuid (FK)",
  "severity": "enum: low | medium | high | critical",
  "resolution_hours": "integer (SLA target in hours)",
  "escalation_enabled": "boolean",
  "escalation_levels": "jsonb",
  "escalation_levels": [
    { "level": 1, "threshold_pct": 100, "notify_role": "supervisor" },
    { "level": 2, "threshold_pct": 150, "notify_role": "hod" },
    { "level": 3, "threshold_pct": 200, "notify_role": "commissioner" }
  ],
  "active": "boolean",
  "created_at": "timestamp",
  "updated_at": "timestamp"
}
```

### EscalationEvent
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK)",
  "escalation_level": "integer 1-3",
  "triggered_by": "string (system or user_id)",
  "notified_user_ids": "uuid[]",
  "escalation_type": "enum: sla_breach | citizen_escalation | manual",
  "notes": "text (nullable)",
  "resolved_at": "timestamp (nullable, when escalation cleared)",
  "created_at": "timestamp"
}
```

### ResolutionPrediction
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK, unique)",
  "predicted_hours": "float",
  "confidence_interval_lower": "float",
  "confidence_interval_upper": "float",
  "model_version": "string",
  "features_snapshot": "jsonb (feature values used for prediction)",
  "actual_hours": "float (nullable, filled when resolved)",
  "prediction_error": "float (nullable, filled when resolved)",
  "created_at": "timestamp"
}
```

### SLABreach
```json
{
  "id": "uuid",
  "complaint_id": "uuid (FK)",
  "sla_rule_id": "uuid (FK)",
  "breached_at": "timestamp",
  "breach_reason": "string (deadline_exceeded)",
  "resolved_after_hours": "float (nullable, how long past SLA)",
  "cleared_at": "timestamp (nullable, when resolved)",
  "created_at": "timestamp"
}
```

---

## API Endpoints (Additions)

### SLA Rules (Admin)
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/sla/rules | List SLA rules |
| POST | /api/sla/rules | Create SLA rule |
| PUT | /api/sla/rules/:id | Update SLA rule |
| DELETE | /api/sla/rules/:id | Deactivate SLA rule |

### Escalations
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/escalations/active | Active escalations |
| GET | /api/escalations/history | Escalation history with filters |
| POST | /api/escalations/:id/resolve | Manually resolve escalation |
| GET | /api/escalations/summary | Escalation stats (by dept, level) |

### Predictions
| Method | Path | Description |
|--------|------|-------------|
| POST | /api/predict/resolution-time | Predict resolution time for a complaint |
| GET | /api/predict/accuracy | Model accuracy metrics |
| POST | /api/predict/retrain | Trigger model retraining |

### SLA Dashboard
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/sla/dashboard/summary | SLA compliance rate, open breaches |
| GET | /api/sla/dashboard/by-department | SLA metrics per department |
| GET | /api/sla/dashboard/by-category | SLA metrics per category |
| GET | /api/sla/dashboard/trending | SLA compliance trend over time |

---

## Implementation Plan

### Step 1: SLA Rule Engine
- Design SLA rules table with default rules:
  - Pothole: 48h (high), 72h (medium)
  - Water leak: 24h (high), 48h (medium)
  - Streetlight: 72h
  - Garbage: 24h (high), 48h (low)
  - Sewage: 24h
- API CRUD for SLA rules (admin only)
- When citizen submits complaint → calculate deadline = created_at + SLA hours

### Step 2: Escalation Scheduler
- Bull queue with repeatable job every 15 minutes
- Job queries: all open complaints where deadline has passed AND escalation_level < max_level
- For each: check current time vs deadline thresholds
  - 100% of deadline passed: Level 1 (notify supervisor)
  - 150% passed: Level 2 (notify HOD)  
  - 200% passed: Level 3 (notify commissioner)
- Send notifications to appropriate users via Twilio SMS + FCM push
- Log escalation event

### Step 3: Expected Resolution Time Display
- On complaint creation, query ML prediction service
- If prediction available: display "Expected by: [date]" to citizen
- If not available: fallback to SLA deadline
- Display on complaint detail page and in SMS updates

### Step 4: ML Prediction Model
- Gather training data from resolved complaints in PostgreSQL
- Features:
  - Category (one-hot encoded)
  - Department (one-hot encoded)
  - Day of week complaint created
  - Month of year
  - Ward/zone (one-hot encoded)
  - Number of open complaints assigned to same worker (load)
  - Historical average resolution time for this category+ward combo
- Target: resolution time in hours (log-transformed)
- Algorithm: Gradient Boosting (XGBoost) or Random Forest
- Train/validation/test split (70/15/15)
- Deploy as ONNX model served via TensorFlow Serving or ONNX Runtime

### Step 5: Prediction Service
- Python Flask/FastAPI microservice wrapping ONNX model
- POST /predict: accepts complaint features, returns predicted hours + confidence interval
- POST /retrain: triggers pipeline to fetch latest data, retrain, update model
- Log prediction error when complaint is resolved (actual vs predicted)
- Track model drift

### Step 6: SLA Dashboard
- SLA compliance rate (percentage resolved within SLA)
- Open breaches list with escalation level
- Department-wise SLA metrics
- Category-wise SLA performance
- Trend chart: compliance rate over last 12 months
- Export breach report as CSV

---

## ML Model Details

### Feature Engineering
```
features = [
  category_encoded (9 one-hot features),
  department_encoded (5 one-hot features),
  day_of_week (1-7, sin/cos transformed),
  month (1-12, sin/cos transformed),
  ward_encoded (N one-hot features),
  worker_current_load (integer),
  category_dept_historical_avg_hours (float),
  is_rainy_season (boolean, from month),
  is_holiday_season (boolean)
]
```

### Model Training Pipeline
```python
import pandas as pd
from sklearn.ensemble import GradientBoostingRegressor
from sklearn.preprocessing import OneHotEncoder
from sklearn.compose import ColumnTransformer
from sklearn.pipeline import Pipeline
import joblib

# Load data
df = pd.read_sql("""
  SELECT 
    c.category, c.assigned_dept, 
    EXTRACT(DOW FROM c.created_at) as day_of_week,
    EXTRACT(MONTH FROM c.created_at) as month,
    w.name as ward,
    (SELECT COUNT(*) FROM complaints c2 
     WHERE c2.assigned_to = c.assigned_to 
     AND c2.status NOT IN ('resolved', 'closed')
     AND c2.created_at < c.created_at) as worker_load,
    EXTRACT(EPOCH FROM (c.resolved_at - c.created_at))/3600 as resolution_hours
  FROM complaints c
  JOIN wards w ON ST_Within(c.location, w.boundary)
  WHERE c.resolved_at IS NOT NULL
""", conn)

# Preprocess
df['resolution_hours'] = np.log1p(df['resolution_hours'])

# Pipeline
categorical_features = ['category', 'assigned_dept', 'ward']
numeric_features = ['day_of_week', 'month', 'worker_load']

preprocessor = ColumnTransformer([
    ('cat', OneHotEncoder(handle_unknown='ignore'), categorical_features),
    ('num', 'passthrough', numeric_features)
])

model = Pipeline([
    ('preprocessor', preprocessor),
    ('regressor', GradientBoostingRegressor(
        n_estimators=200, max_depth=5, learning_rate=0.1
    ))
])

model.fit(X_train, y_train)
```

---

## Testing Strategy

### Unit Tests
- SLA deadline calculation
- Escalation level computation
- Notification dispatch on escalation
- ML model feature pipeline consistency
- SLA rule CRUD validation

### Integration Tests
- Complaint created → SLA rule applied → deadline set correctly
- Deadline passes → escalation triggered → notification sent
- Escalation resolved → system clears escalation
- ML prediction endpoint returns valid prediction for valid input
- Model retraining pipeline completes without error

### ML Model Evaluation
- R² score ≥ 0.6 on holdout test set
- Mean Absolute Error ≤ 24 hours
- 80% of predictions within ±50% of actual
- Monthly retraining to combat drift

---

## Acceptance Criteria

- [ ] Admin can create SLA rules per category (e.g., pothole = 48 hours)
- [ ] New complaint auto-calculates deadline based on SLA rule
- [ ] Citizen sees "Expected by: June 15, 2026" on complaint detail
- [ ] Complaint at 100% of deadline → supervisor notified via SMS
- [ ] Complaint at 150% of deadline → department head notified
- [ ] Complaint at 200% of deadline → commissioner notified
- [ ] Escalation events logged with full audit trail
- [ ] Admin dashboard shows SLA compliance rate (e.g., 87%)
- [ ] Admin sees list of active breaches with escalation level
- [ ] ML model predicts resolution time on new complaints
- [ ] Predicted time updates as complaint ages (dynamic)
- [ ] Prediction accuracy dashboard shows model performance
- [ ] Admin can trigger model retraining
