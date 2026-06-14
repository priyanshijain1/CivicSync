# Phase 4: Analytics & Admin Intelligence — `civic-analytics`

## Project Overview

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks) via a mobile app or SMS. Municipal administrators get data-driven insights into complaint trends, department performance, and city-wide hotspots.

**Business Problem:** Municipalities have no data-driven view of their operations. They cannot answer basic questions like: Which department is slowest? Which ward has the most complaints? Are complaints increasing month-over-month?

---

## What This Phase Delivers

Phase 4 adds comprehensive analytics, dashboards, automated reports, and data visualization for municipal administrators.

### Features
- Department-wise resolution time metrics (average, median, percentile)
- Hotspot maps (complaint density by ward/zone)
- Monthly trend reports (auto-generated PDF)
- Worker performance dashboard
- SLA breach alerts
- Complaint volume forecasting
- Export to CSV/PDF
- Custom date range filtering

### Pre-requisite
- Phase 1 (civic-core) must be deployed — this phase reads from the existing PostgreSQL database

---

## Full Tech Stack (Phase 4 Only)

| Component | Technology | Purpose |
|-----------|-----------|---------|
| Backend | Node.js (Express) | Analytics API endpoints |
| Dashboard Frontend | React 18 + Recharts / D3.js | Interactive charts and graphs |
| Map Visualization | Mapbox GL JS + heatmap layer | Hotspot density maps |
| PDF Generation | Puppeteer (headless Chrome) | Automated monthly reports |
| CSV Export | json2csv | Raw data export |
| Scheduler | node-cron | Periodic report generation |
| PostgreSQL | Phase 1 DB + Materialized Views | Aggregated query performance |
| Redis | Phase 1 cache | Cache expensive aggregations |

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│                 Admin Dashboard (React)               │
│                                                       │
│  ┌────────────────┐  ┌────────────────────────────┐  │
│  │  Overview Cards │  │  Trend Charts             │  │
│  │  - Total        │  │  - Monthly complaints     │  │
│  │  - Open         │  │  - Resolution time trend  │  │
│  │  - Avg time     │  │  - Department comparison  │  │
│  │  - SLA breaches │  │  - Worker productivity    │  │
│  └────────────────┘  └────────────────────────────┘  │
│                                                       │
│  ┌────────────────┐  ┌────────────────────────────┐  │
│  │  Hotspot Map   │  │  Data Tables               │  │
│  │  - Heat layer  │  │  - Sortable columns        │  │
│  │  - Ward filter │  │  - Export buttons          │  │
│  │  - Time anim   │  │  - Pagination              │  │
│  └────────────────┘  └────────────────────────────┘  │
└──────────────────────┬────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│              Analytics Service (Node.js)               │
│                                                         │
│  ┌─────────────────────┐  ┌────────────────────────┐  │
│  │  Aggregation Engine  │  │  Report Generator      │  │
│  │                      │  │                        │  │
│  │  - Materialized view │  │  - PDF via Puppeteer   │  │
│  │  - Query builder     │  │  - CSV export          │  │
│  │  - Caching layer     │  │  - Scheduled cron      │  │
│  └─────────────────────┘  └────────────────────────┘  │
│                                                         │
│  ┌────────────────────────────────────────────────┐   │
│  │  SLA Monitor                                    │   │
│  │  - Check open complaints against SLA rules      │   │
│  │  - Alert on breach                              │   │
│  └────────────────────────────────────────────────┘   │
└────────┬───────────────────────────────────────────────┘
         │
┌────────▼───────────────────────────────────────────────┐
│              PostgreSQL + Materialized Views            │
│                                                         │
│  mv_daily_complaint_counts                              │
│  mv_department_performance                              │
│  mv_worker_productivity                                  │
│  mv_ward_complaint_density                              │
│  mv_resolution_time_percentiles                         │
└─────────────────────────────────────────────────────────┘
```

---

## Data Models (Additions)

### AnalyticsCache
```json
{
  "id": "uuid",
  "cache_key": "string (unique)",
  "data": "jsonb",
  "expires_at": "timestamp",
  "created_at": "timestamp"
}
```

### ScheduledReport
```json
{
  "id": "uuid",
  "name": "string",
  "type": "enum: daily | weekly | monthly",
  "config": "jsonb (filters, metrics to include)",
  "format": "enum: pdf | csv",
  "recipient_emails": "string[]",
  "last_generated_at": "timestamp (nullable)",
  "next_scheduled_at": "timestamp",
  "enabled": "boolean",
  "created_at": "timestamp"
}
```

---

## Materialized Views

### mv_daily_complaint_counts
```sql
CREATE MATERIALIZED VIEW mv_daily_complaint_counts AS
SELECT 
  DATE(created_at) as date,
  category,
  department_id,
  status,
  COUNT(*) as count
FROM complaints
GROUP BY DATE(created_at), category, department_id, status;
```

### mv_department_performance
```sql
CREATE MATERIALIZED VIEW mv_department_performance AS
SELECT 
  d.id as department_id,
  d.name as department_name,
  COUNT(c.id) as total_complaints,
  COUNT(CASE WHEN c.status = 'resolved' THEN 1 END) as resolved_count,
  AVG(CASE WHEN c.resolved_at IS NOT NULL 
      THEN EXTRACT(EPOCH FROM (c.resolved_at - c.created_at))/3600 
  END) as avg_resolution_hours,
  PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY 
    CASE WHEN c.resolved_at IS NOT NULL 
      THEN EXTRACT(EPOCH FROM (c.resolved_at - c.created_at))/3600 
    END) as median_resolution_hours,
  PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY 
    CASE WHEN c.resolved_at IS NOT NULL 
      THEN EXTRACT(EPOCH FROM (c.resolved_at - c.created_at))/3600 
    END) as p90_resolution_hours
FROM departments d
LEFT JOIN complaints c ON c.assigned_dept = d.id
GROUP BY d.id, d.name;
```

### mv_ward_complaint_density
```sql
CREATE MATERIALIZED VIEW mv_ward_complaint_density AS
SELECT 
  w.id as ward_id,
  w.name as ward_name,
  COUNT(c.id) as complaint_count,
  COUNT(CASE WHEN c.status != 'resolved' THEN 1 END) as open_count,
  AVG(citizen_rating) as avg_rating
FROM wards w
LEFT JOIN complaints c ON ST_Within(c.location, w.boundary)
GROUP BY w.id, w.name;
```

---

## API Endpoints (Additions)

| Method | Path | Description |
|--------|------|-------------|
| GET | /api/analytics/overview | Summary cards (total, open, avg time, SLA breaches) |
| GET | /api/analytics/trends | Monthly complaint counts (filterable by dept/category) |
| GET | /api/analytics/departments | Department performance comparison |
| GET | /api/analytics/workers | Worker productivity metrics |
| GET | /api/analytics/hotspots | Complaint density by ward/area |
| GET | /api/analytics/resolution-time | Resolution time distribution (percentiles) |
| GET | /api/analytics/categories | Complaint volume breakdown by category |
| GET | /api/analytics/export/csv | Export filtered data as CSV |
| POST | /api/analytics/reports/generate | Generate on-demand PDF report |
| GET | /api/analytics/reports | List of generated reports |
| GET | /api/analytics/reports/:id/download | Download generated report |
| GET | /api/analytics/sla/breaches | Current and past SLA breaches |

---

## Implementation Plan

### Step 1: Database Layer
- Create all materialized views for common aggregations
- Create indexes on complaint table for query performance (created_at, department_id, status, location)
- Set up cron job to refresh materialized views (every 15 min for near-real-time)
- Create stored procedures for percentile calculations

### Step 2: Analytics Service
- Aggregation Engine: build parameterized query builder with caching
- Cache layer: Redis TTL cache for expensive queries (TTL: 5 min)
- Implement all analytics API endpoints

### Step 3: Dashboard Frontend
- Overview cards: total complaints, open, avg resolution time, SLA breaches (with trend arrows)
- Trend charts: line chart of monthly complaints with dept filter
- Department comparison: bar chart comparing resolution times
- Worker table: name, complaints assigned, resolved, avg time, rating
- Hotspot map: Mapbox heatmap layer colored by complaint density
- Category pie chart: breakdown by category

### Step 4: Hotspot Map
- GeoJSON aggregation of complaints by ward
- Heatmap layer (density-based, not point-based for privacy)
- Time slider to animate changes over months
- Color scale: green (low) → yellow → red (high)

### Step 5: Report Generation
- Puppeteer-based PDF generation: HTML template → PDF
- Monthly report structure:
  - Executive summary
  - Department performance table
  - Top 5 categories
  - Resolution time trends
  - Hotspot wards
  - SLA breach summary
- Report scheduler with node-cron
- Email delivery (optional, via nodemailer or SES)

### Step 6: SLA Monitor
- Configurable SLA rules per complaint category (e.g., pothole: 48h, water leak: 24h)
- Background cron checks open complaints against SLA
- Alert notifications to department head on breach
- SLA breach log for audit

---

## Dashboard Layout

```
┌──────────────────────────────────────────────────────┐
│  Analytics Dashboard                    [Date Range]  │
├──────────┬──────────┬──────────┬─────────────────────┤
│  Total    │  Open    │  Avg Res │  SLA Breaches      │
│  12,847   │  1,234   │  3.2 days│  23 this month     │
│  ▲ 12%   │  ▼ 5%    │  ▲ 8%    │  ▼ 15%             │
├──────────┴──────────┴──────────┴─────────────────────┤
│  ┌────────────────────┐  ┌────────────────────────┐  │
│  │  Monthly Trends    │  │  By Department         │  │
│  │  (Line Chart)      │  │  (Bar Chart)           │  │
│  │                    │  │                        │  │
│  │  ▁▃▆█▇▆▅▆▇█▇▆      │  │  Roads    ████████    │  │
│  │                    │  │  Water    ██████       │  │
│  └────────────────────┘  │  Electric ███████      │  │
│                           │  Sanit    █████       │  │
│  ┌────────────────────┐  └────────────────────────┘  │
│  │  Hotspot Map       │  ┌────────────────────────┐  │
│  │  (Mapbox Heatmap)  │  │  Top Categories        │  │
│  │                    │  │  (Pie/Doughnut)        │  │
│  │  [ CITY MAP ]      │  │                        │  │
│  │                    │  │  Pothole: 32%          │  │
│  │                    │  │  Garbage: 24%          │  │
│  └────────────────────┘  │  Streetlight: 18%      │  │
│                           └────────────────────────┘  │
├──────────────────────────────────────────────────────┤
│  Department Performance Table                         │
│  ┌─────────┬──────┬────────┬────────┬──────┬──────┐ │
│  │ Dept    │ Total│ Resolved│ Avg h  │ P90  │Rating│ │
│  ├─────────┼──────┼────────┼────────┼──────┼──────┤ │
│  │ Roads   │ 4,200│  3,800 │  48    │ 120  │ 4.2  │ │
│  │ Water   │ 2,100│  1,900 │  72    │ 168  │ 3.8  │ │
│  └─────────┴──────┴────────┴────────┴──────┴──────┘ │
└──────────────────────────────────────────────────────┘
```

---

## Testing Strategy

### Unit Tests
- Aggregation query correctness
- Cache hit/miss behavior
- Report generation template rendering
- SLA rule evaluation logic

### Integration Tests
- Analytics endpoints return correct data shape
- Materialized view refresh works
- PDF report generates with proper content
- CSV export has correct columns and rows
- SLA monitor correctly identifies breaches

### Performance Tests
- Dashboard loads < 2 seconds with 100K complaints
- Materialized view refresh < 30 seconds
- Cache reduces query time by 90%

---

## Acceptance Criteria

- [ ] Admin dashboard loads with overview cards showing live data
- [ ] Monthly trend chart shows complaint volume over selected period
- [ ] Department comparison chart shows resolution time per department
- [ ] Hotspot map displays complaint density color-coded by ward
- [ ] Admin can filter by date range (all charts update)
- [ ] Admin can export filtered data as CSV with one click
- [ ] Monthly PDF report generates with executive summary and charts
- [ ] SLA monitor flags complaints past their deadline
- [ ] SLA breach alerts are sent to department head
- [ ] Worker performance table shows individual productivity metrics
- [ ] Category breakdown chart shows top complaint types
- [ ] All charts and tables load in under 2 seconds
