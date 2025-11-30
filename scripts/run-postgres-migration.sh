#!/bin/bash

# PostgreSQL Migration Script
# This script applies the database migration to create cities and forecast tables

set -e

echo "=== PostgreSQL Migration Script ==="
echo "Starting database migration..."

# Check if ansible-playbook is available
if ! command -v ansible-playbook &> /dev/null; then
    echo "Error: ansible-playbook is not installed or not in PATH"
    exit 1
fi

# Check if we're in the correct directory
if [ ! -f "ansible/playbooks/postgres-migration.yml" ]; then
    echo "Error: Migration playbook not found. Please run this script from the project root directory."
    exit 1
fi

# Run the migration playbook
echo "Running Ansible migration playbook..."
ansible-playbook \
    -i ansible/inventories/production/hosts.yml \
    ansible/playbooks/postgres-migration.yml  --vault-password-file=.vault_pass

echo "=== Migration completed successfully! ==="
echo "Tables 'cities' and 'forecast' have been created in the PostgreSQL database."