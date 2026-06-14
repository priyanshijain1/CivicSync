-- 001_create_users.sql
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name VARCHAR(255) NOT NULL,
  phone VARCHAR(20) UNIQUE NOT NULL,
  email VARCHAR(255) UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role VARCHAR(20) NOT NULL DEFAULT 'citizen' CHECK (role IN ('citizen', 'worker', 'admin')),
  department_id UUID,
  ward VARCHAR(100),
  is_phone_verified BOOLEAN DEFAULT false,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

-- 002_create_departments.sql
CREATE TABLE departments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name VARCHAR(255) NOT NULL,
  description TEXT,
  created_at TIMESTAMP DEFAULT NOW()
);

-- 003_create_complaints.sql
CREATE TABLE complaints (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  ticket_id VARCHAR(30) UNIQUE NOT NULL,
  citizen_id UUID NOT NULL REFERENCES users(id),
  category VARCHAR(50) NOT NULL,
  department_id UUID REFERENCES departments(id),
  description TEXT NOT NULL,
  location GEOGRAPHY(POINT, 4326) NOT NULL,
  address_string TEXT,
  photo_urls TEXT[],
  status VARCHAR(20) NOT NULL DEFAULT 'received' CHECK (status IN ('received', 'assigned', 'in_progress', 'resolved', 'closed')),
  assigned_to UUID REFERENCES users(id),
  assigned_dept UUID REFERENCES departments(id),
  resolution_notes TEXT,
  resolution_photo_urls TEXT[],
  expected_resolution_date DATE,
  citizen_rating INTEGER CHECK (citizen_rating BETWEEN 1 AND 5),
  resolved_at TIMESTAMP,
  closed_at TIMESTAMP,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_complaints_citizen ON complaints(citizen_id);
CREATE INDEX idx_complaints_status ON complaints(status);
CREATE INDEX idx_complaints_dept ON complaints(assigned_dept);
CREATE INDEX idx_complaints_location ON complaints USING GIST(location);
CREATE INDEX idx_complaints_created ON complaints(created_at DESC);

-- 004_create_status_logs.sql
CREATE TABLE status_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  complaint_id UUID NOT NULL REFERENCES complaints(id),
  from_status VARCHAR(20),
  to_status VARCHAR(20) NOT NULL,
  changed_by UUID NOT NULL REFERENCES users(id),
  notes TEXT,
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_status_logs_complaint ON status_logs(complaint_id);

-- 005_ticket_id_sequence.sql
CREATE SEQUENCE ticket_id_seq START 1;

CREATE OR REPLACE FUNCTION generate_ticket_id()
RETURNS TRIGGER AS $$
DECLARE
  next_val INTEGER;
  year_str VARCHAR(4);
BEGIN
  year_str := EXTRACT(YEAR FROM NOW())::VARCHAR;
  next_val := NEXTVAL('ticket_id_seq');
  NEW.ticket_id := 'CMP-' || year_str || '-' || LPAD(next_val::TEXT, 4, '0');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_complaints_ticket_id
  BEFORE INSERT ON complaints
  FOR EACH ROW
  EXECUTE FUNCTION generate_ticket_id();
