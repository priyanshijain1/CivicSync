# Phase 6: Knowledge Graph & RAG — `civic-knowledge`

## Project Overview

A civic complaint resolution platform that lets citizens report issues (potholes, broken streetlights, garbage dumping, water leaks). This phase adds a knowledge graph connecting complaints, locations, departments, and resolution actions, plus a Retrieval-Augmented Generation (RAG) system for natural language queries across complaint history.

**Business Problem:** Municipal knowledge is siloed across thousands of resolved complaints. Admins cannot ask "Has this intersection had recurring drainage issues?" or "What was the fix for the water leak on MG Road last time?" without manually searching complaint records. Knowledge gained from past resolutions is never reused.

---

## What This Phase Delivers

Phase 6 adds semantic understanding of complaint history through a knowledge graph and RAG pipeline. Admins can query using natural language and get AI-generated answers grounded in actual complaint data.

### Features
- RAG-powered query: "Has this intersection had recurring drainage complaints?"
- Knowledge graph connecting: complaints → locations → departments → resolution actions
- AI-suggested resolution actions based on similar past complaints
- Preventive maintenance recommendations (locations with >3 complaints in 30 days)
- Graph visualization of complaint relationships
- Natural language dashboard search

### Pre-requisite
- Phase 1 (civic-core) for base complaint data
- Phase 2 (civic-ai) for embedding pipeline
- Phase 4 (civic-analytics) for historical aggregation data

---

## Full Tech Stack (Phase 6 Only)

| Component | Technology | Purpose |
|-----------|-----------|---------|
| Knowledge Graph DB | PostgreSQL + pgvector + recursive CTEs | Graph relationships + vector search |
| RAG Pipeline | LangChain.js (Node.js) | Retrieval + generation orchestration |
| Vector Search | pgvector (PostgreSQL extension) | Semantic similarity on complaint embeddings |
| LLM | OpenAI GPT-4o-mini / Claude 3 Haiku | Answer generation from retrieved context |
| Graph Visualization | Cytoscape.js / D3.js force-directed graph | Interactive knowledge graph UI |
| Graph API | Node.js (Express) | Graph query endpoints |
| Embedding Pipeline | Phase 2 AI Service (extended) | Generate embeddings for graph nodes |

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│                 Knowledge Graph UI                    │
│                                                       │
│  ┌─────────────────┐  ┌──────────────────────────┐  │
│  │  Search Bar      │  │  Graph Explorer          │  │
│  │  (Natural Lang)  │  │                          │  │
│  │                  │  │  - Complaint nodes       │  │
│  │  "Show me drainage│  │  - Location nodes       │  │
│  │   complaints at  │  │  - Department nodes      │  │
│  │   MG Road"       │  │  - Relationship edges    │  │
│  └────────┬─────────┘  │  - Click to drill down   │  │
│           │            └──────────────────────────┘  │
│           │                                           │
│  ┌────────▼───────────────────────────────────────┐  │
│  │  RAG Answer Panel                               │  │
│  │                                                  │  │
│  │  "MG Road intersection has had 4 drainage        │  │
│  │   complaints since Jan 2025. 3 were resolved      │  │
│  │   by cleaning blocked drains. 1 required pipe     │  │
│  │   replacement. Recommendation: quarterly drain    │  │
│  │   cleaning in monsoon season."                    │  │
│  │                                                  │  │
│  │  Sources: CMP-2025-0123, CMP-2025-0456, ...     │  │
│  └──────────────────────────────────────────────────┘  │
└──────────────────────┬────────────────────────────────┘
                       │
┌──────────────────────▼────────────────────────────────┐
│              RAG Pipeline (LangChain)                  │
│                                                         │
│  ┌──────────────┐  ┌──────────────┐  ┌─────────────┐  │
│  │  Query       │  │  Retriever   │  │  Generator  │  │
│  │  Understanding│  │              │  │             │  │
│  │              │  │  1. Graph    │  │  1. Context  │  │
│  │  1. Extract  │  │     search   │  │     assemble │  │
│  │     entities │  │  2. Vector   │  │  2. Prompt   │  │
│  │  2. Identify │  │     search   │  │  3. LLM call │  │
│  │     intent   │  │  3. Time     │  │  4. Format   │  │
│  │  3. Extract  │  │     filter   │  │  5. Cite src │  │
│  │     filters  │  │  4. Merge    │  │             │  │
│  └──────────────┘  └──────────────┘  └─────────────┘  │
└────────┬───────────────────────────────────────────────┘
         │
┌────────▼───────────────────────────────────────────────┐
│                 Data Layer                              │
│                                                         │
│  ┌────────────────────────────────────────────────┐   │
│  │  PostgreSQL + pgvector                          │   │
│  │                                                  │   │
│  │  Tables:                                         │   │
│  │  - complaints (Phase 1)                          │   │
│  │  - departments (Phase 1)                         │   │
│  │  - complaint_embeddings (pgvector, Phase 2)      │   │
│  │                                                  │   │
│  │  Graph Structure (using JSONB + FK relationships):│   │
│  │  - Nodes: complaint, location, department,        │   │
│  │           worker, category, resolution_action     │   │
│  │  - Edges: located_at, assigned_to, resolved_by,   │   │
│  │           similar_to, recurred_at                 │   │
│  └────────────────────────────────────────────────┘   │
└───────────────────────────────────────────────────────┘
```

---

## Knowledge Graph Schema

### Node Types

| Node Type | Label | Properties | Source |
|-----------|-------|------------|--------|
| Complaint | `complaint` | id, ticket_id, category, status, created_at, description | complaints table |
| Location | `location` | id, name, type (intersection/ward/landmark), lat, lng | derived from complaint geo + wards |
| Department | `department` | id, name | departments table |
| Worker | `worker` | id, name, role | users table |
| Category | `category` | id, name, keywords | complaint categories |
| ResolutionAction | `resolution_action` | id, action_type, description | extracted from resolution notes |

### Edge Types

| Edge | Source → Target | Meaning | Properties |
|------|----------------|---------|------------|
| `located_at` | Complaint → Location | Where complaint occurred | distance_m |
| `assigned_to` | Complaint → Department | Which department handles | |
| `resolved_by` | Complaint → Worker | Who resolved it | resolution_time_hours |
| `belongs_to` | Complaint → Category | Complaint category | |
| `took_action` | Complaint → ResolutionAction | What action was taken | |
| `similar_to` | Complaint → Complaint | Semantically similar | similarity_score |
| `recurred_at` | Complaint → Location | Location had prior complaint | days_since_last |
| `handles` | Department → Category | Dept handles this category | |

---

## Data Models (Additions)

### KnowledgeGraphNode
```json
{
  "id": "uuid",
  "node_type": "string (complaint, location, department, etc.)",
  "external_id": "string (FK to source table)",
  "label": "string (display name)",
  "properties": "jsonb",
  "embedding": "vector(1536) (nullable)",
  "created_at": "timestamp"
}
```

### KnowledgeGraphEdge
```json
{
  "id": "uuid",
  "source_node_id": "uuid (FK)",
  "target_node_id": "uuid (FK)",
  "edge_type": "string (located_at, assigned_to, etc.)",
  "properties": "jsonb",
  "weight": "float (nullable, for ranking)",
  "created_at": "timestamp"
}
```

### RAGQueryLog
```json
{
  "id": "uuid",
  "query_text": "text",
  "parsed_intent": "string",
  "retrieved_nodes": "jsonb (list of {id, type, score})",
  "generated_answer": "text",
  "sources_cited": "string[] (ticket IDs)",
  "user_rated_helpful": "boolean (nullable)",
  "latency_ms": "integer",
  "created_at": "timestamp"
}
```

---

## API Endpoints (Additions)

### Knowledge Graph
| Method | Path | Description |
|--------|------|-------------|
| GET | /api/knowledge/graph/:complaintId | Get subgraph around a complaint |
| GET | /api/knowledge/location/:locationId | Get all complaints at this location |
| GET | /api/knowledge/recurring | Locations with recurring complaints (>3 in 30 days) |
| GET | /api/knowledge/similar/:complaintId | Find similar resolved complaints |

### RAG
| Method | Path | Description |
|--------|------|-------------|
| POST | /api/rag/query | Natural language query against knowledge base |
| GET | /api/rag/history | Query history |
| POST | /api/rag/feedback | Rate helpfulness of previous answer |

### Graph Maintenance (Admin)
| Method | Path | Description |
|--------|------|-------------|
| POST | /api/knowledge/rebuild | Rebuild entire knowledge graph |
| POST | /api/knowledge/incremental-update | Update graph with new complaints |
| GET | /api/knowledge/stats | Graph statistics (nodes, edges, density) |

---

## Implementation Plan

### Step 1: Database Setup
- Install pgvector extension on PostgreSQL
- Create knowledge_graph_nodes and knowledge_graph_edges tables
- Create indexes for graph traversal:
  - edge_type index
  - source_node_id index
  - target_node_id index
- Create vector index on node embeddings (IVFFlat with cosine distance)

### Step 2: Graph Builder
- Batch process all existing complaints into graph nodes + edges
- Node creation:
  - Each complaint becomes a node
  - Each unique location (by lat/lng rounded to 5 decimals) becomes a node
  - Departments, workers, categories become nodes
- Edge creation:
  - located_at: complaint → location (spatial join)
  - assigned_to: complaint → department
  - resolved_by: complaint → worker (if resolved)
  - similar_to: complaint → complaint (via embedding similarity > 0.85)
  - recurred_at: complaint → location (if location has prior complaints)
- Incremental update: when new complaint is created, add its nodes + edges

### Step 3: Embeddings for Graph Nodes
- Every complaint node gets an embedding from its description + category + resolution notes
- Location nodes get embedding from location name + ward + aggregated complaint descriptions
- Store embeddings in pgvector column
- Use same embedding model as Phase 2 (text-embedding-3-small)

### Step 4: RAG Pipeline
- Query Understanding:
  - Parse natural language query to extract: entities (intersection names, departments), intent (find/compare/analyze), time filters
  - Use a small LLM call for parsing
- Retrieval:
  1. Graph traversal: find connected nodes
  2. Vector search: find semantically similar complaints
  3. Time filter: restrict to date range if specified
  4. Merge: combine results, deduplicate, rank by relevance
- Generation:
  - Context window construction: retrieved complaint summaries + graph structure
  - LLM prompt with context + instructions to cite sources
  - Return: answer + list of cited ticket IDs
- Logging: store every query + result for improvement

### Step 5: RAG Prompt Design

```
You are a municipal knowledge assistant. You have access to complaint history
data for [City Name]. Answer the user's question based ONLY on the provided context.

CONTEXT:
{% for complaint in retrieved_complaints %}
- Ticket {{ complaint.ticket_id }} ({{ complaint.created_at }})
  Category: {{ complaint.category }}
  Location: {{ complaint.location_name }}
  Status: {{ complaint.status }}
  Resolution: {{ complaint.resolution_notes }}
{% endfor %}

GRAPH RELATIONSHIPS:
{% for edge in relevant_edges %}
{{ edge.source }} --[{{ edge.type }}]--> {{ edge.target }}
{% endfor %}

INSTRUCTIONS:
1. Answer based only on the provided context
2. If the context doesn't contain enough information, say so
3. Cite specific ticket IDs for each claim
4. If patterns emerge (recurring issues), mention them
5. Suggest preventive actions if applicable

QUESTION: {{ user_query }}

ANSWER (with citations):
```

### Step 6: Preventive Maintenance Recommendations
- Cron job that queries for locations with >3 complaints in rolling 30-day window
- For each hotspot: aggregate complaint types, resolution actions, time pattern
- Generate recommendation: "MG Road intersection has had 4 drainage complaints. 
  Action taken: drain cleaning (3x), pipe replacement (1x).
  Recommend: quarterly drain cleaning before monsoon season."
- Store as recommendation record
- Display on admin dashboard

### Step 7: Graph Visualization
- React component using Cytoscape.js or D3 force-directed graph
- Center on a complaint or location node
- Expand/collapse connected nodes
- Color code by node type (red=complaint, blue=location, green=department)
- Edge thickness = relationship weight
- Click node → show detail sidebar
- Search bar with autocomplete for locations/ticket IDs

---

## Testing Strategy

### Unit Tests
- Graph builder: correct node/edge extraction from complaint
- Embedding: dimension, normalization, storage/retrieval
- RAG query parser: entity extraction, intent classification
- Preventive maintenance: correct hotspot detection

### Integration Tests
- New complaint created → graph updated with new nodes + edges
- RAG query: "show me drainage issues at MG Road" → returns relevant complaints with citations
- RAG query with no relevant data → returns "I don't have enough information"
- Similar complaint search returns correct nearest neighbors
- Preventive maintenance identifies hotspot correctly

### Evaluation Tests
- RAG answer helpfulness rating > 80% (measured via user feedback)
- Graph traversal < 500ms for subgraph of 100 nodes
- Embedding similarity search < 200ms for 50K vectors (with IVFFlat index)

---

## Acceptance Criteria

- [ ] Admin searches "drainage complaints at MG Road" → gets answer with cited ticket IDs
- [ ] Admin searches "which department handles the most pothole complaints?" → accurate graph-based answer
- [ ] Admin opens complaint detail → sees similar past complaints panel
- [ ] Admin opens location detail → sees timeline of all complaints at that spot
- [ ] Recurring location (4+ complaints in 30 days) → flagged as hotspot
- [ ] Preventive maintenance recommendation generated for hotspots
- [ ] Graph visualization shows interactive map of related complaints
- [ ] Click node → expand connected subgraph
- [ ] New complaint auto-added to graph
- [ ] Graph rebuild from scratch completes correctly
- [ ] RAG correctly says "I don't know" when data is insufficient
- [ ] All answers include source citations (ticket IDs)
