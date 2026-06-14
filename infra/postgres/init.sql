-- Enable PostGIS
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS postgis_topology;

-- Create departments (seeded data)
INSERT INTO departments (id, name, description) VALUES
  (gen_random_uuid(), 'Roads', 'Road maintenance, potholes, pavements'),
  (gen_random_uuid(), 'Water Supply', 'Water distribution, pipe repairs, leaks'),
  (gen_random_uuid(), 'Electricity', 'Streetlights, power lines, transformers'),
  (gen_random_uuid(), 'Sanitation', 'Garbage collection, waste management, drains'),
  (gen_random_uuid(), 'Sewage Board', 'Sewage lines, treatment plants'),
  (gen_random_uuid(), 'Anti-Encroachment', 'Illegal construction, footpath encroachment'),
  (gen_random_uuid(), 'Police', 'Noise complaints, public safety'),
  (gen_random_uuid(), 'Animal Control', 'Stray animals, pet issues'),
  (gen_random_uuid(), 'Parks & Gardens', 'Tree falls, garden maintenance');
