# PostgreSQL Database Migration

## Overview

This document describes how to apply database migrations to create the required tables and sequences for the autobase application.

## Migration Details

The migration creates the following database objects:

### Sequences
- `public.cities_id_seq` - Sequence for cities table primary key
- `public.forecast_id_seq` - Sequence for forecast table primary key

### Tables
- `public.cities` - Stores city information
  - `id` (BIGINT, PRIMARY KEY) - Auto-incrementing primary key
  - `name` (VARCHAR(255)) - City name

- `public.forecast` - Stores weather forecast data
  - `id` (BIGINT, PRIMARY KEY) - Auto-incrementing primary key
  - `cityId` (BIGINT) - Foreign key to cities table
  - `dateTime` (BIGINT) - Timestamp
  - `temperature` (INTEGER) - Temperature value
  - `summary` (TEXT) - Weather summary description
  - Foreign key constraint to cities table with CASCADE delete

## Prerequisites

1. PostgreSQL with Patroni must be deployed and running
2. Ansible must be installed on the control node
3. SSH access to PostgreSQL servers with sudo privileges

## Running the Migration

### Option 1: Using the convenience script (Recommended)

```bash
# From the project root directory
./scripts/run-postgres-migration.sh
```

The script will:
- Check prerequisites
- Run the Ansible migration playbook
- Provide feedback on success/failure

### Option 2: Running Ansible directly

```bash
# From the project root directory
ansible-playbook \
  -i ansible/inventories/production/hosts.yml \
  ansible/playbooks/postgres-migration.yml \
  --ask-become-pass
```

## Migration Safety Features

- **Idempotent**: Uses `IF NOT EXISTS` clauses to prevent errors if objects already exist
- **Verification**: Includes verification step to confirm tables were created successfully
- **Cleanup**: Automatically removes temporary SQL files after execution
- **Rollback-safe**: Can be safely re-run without causing data loss

## Troubleshooting

### Common Issues

1. **PostgreSQL not ready**
   - Ensure Patroni service is running
   - Check if PostgreSQL is accepting connections on port 5432

2. **Permission denied**
   - Verify SSH key authentication is working
   - Ensure the user has sudo privileges

3. **Connection refused**
   - Check firewall settings
   - Verify PostgreSQL is listening on the correct interface

### Verification Commands

After migration, you can verify the database structure:

```sql
-- List tables
SELECT table_name FROM information_schema.tables 
WHERE table_schema = 'public' ORDER BY table_name;

-- List sequences
SELECT sequence_name FROM information_schema.sequences 
WHERE sequence_schema = 'public' ORDER BY sequence_name;

-- Check table structure
\d public.cities
\d public.forecast
```

## Manual SQL Execution

If you need to run the migration manually, connect to the PostgreSQL database and execute:

```sql
-- Create sequences
CREATE SEQUENCE IF NOT EXISTS public.cities_id_seq;
ALTER SEQUENCE cities_id_seq OWNED BY public.cities.id;

CREATE SEQUENCE IF NOT EXISTS public.forecast_id_seq;
ALTER SEQUENCE forecast_id_seq OWNED BY public.forecast.id;

-- Create tables
CREATE TABLE IF NOT EXISTS public.cities (
    id BIGINT PRIMARY KEY NOT NULL DEFAULT nextval('public.cities_id_seq'::regclass),
    name CHARACTER VARYING(255)
);

CREATE TABLE IF NOT EXISTS public.forecast (
    id BIGINT PRIMARY KEY NOT NULL DEFAULT nextval('public.forecast_id_seq'::regclass),
    "cityId" BIGINT,
    "dateTime" BIGINT,
    temperature INTEGER,
    summary TEXT,
    FOREIGN KEY ("cityId") REFERENCES public.cities (id)
        MATCH SIMPLE ON UPDATE NO ACTION ON DELETE CASCADE
);
```

## Next Steps

After successful migration:
1. Verify the application can connect to the database
2. Test CRUD operations on the new tables
3. Update application configuration if needed
4. Consider adding initial seed data if required