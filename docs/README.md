# MFTI Autobase - Production-Ready Deployment

This repository contains a complete production-ready setup for the Autobase application, featuring a highly available PostgreSQL cluster with Patroni, ETCD for distributed coordination, HAProxy for load balancing, and Kubernetes deployment with Helm charts.

## Architecture Overview

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Kubernetes    │    │    Ansible      │    │    External     │
│                 │    │                 │    │                 │
│  ┌───────────┐  │    │  ┌───────────┐  │    │  ┌───────────┐  │
│  │    API    │  │    │  │   etcd    │  │    │  │  HAProxy  │  │
│  │  (Helm)   │  │────┼─►│ Patroni   │  │    │  │           │  │
│  │           │  │    │  │PostgreSQL │  │    │  │           │  │
│  └───────────┘  │    │  └───────────┘  │    │  └───────────┘  │
│       │         │    └─────────────────┘    └─────────────────┘
│  ┌───────────┐  │
│  │  Ingress  │  │
│  │   Nginx   │  │
│  └───────────┘  │
└─────────────────┘
```

## Components

### Infrastructure Layer (Ansible)
- **ETCD Cluster** (3 nodes): Distributed key-value store for configuration and service discovery
- **PostgreSQL + Patroni** (3 nodes): High-availability PostgreSQL cluster with automatic failover
- **HAProxy** (1 node): Load balancer for PostgreSQL connections with health checks

### Application Layer (Kubernetes)
- **API Service**: Main application deployed via Helm chart
- **Ingress Controller**: External access management
- **Monitoring**: Prometheus metrics and ServiceMonitor
- **Autoscaling**: Horizontal Pod Autoscaler

## Prerequisites

### System Requirements
- **ETCD Nodes**: 3 VMs (minimum 2 CPU, 4GB RAM, 20GB disk)
- **PostgreSQL Nodes**: 3 VMs (minimum 4 CPU, 8GB RAM, 100GB disk)
- **HAProxy Node**: 1 VM (minimum 2 CPU, 4GB RAM, 20GB disk)
- **Kubernetes Cluster**: v1.24+ with ingress controller

### Software Requirements
- Ansible 2.9+
- Python 3.8+
- Helm 3.8+
- kubectl 1.24+
- PostgreSQL client tools

## Quick Start

### 1. Infrastructure Deployment

#### Configure Inventory
Edit the inventory file with your actual server IPs:

```bash
vim ansible/inventories/production/hosts.yml
```

#### Deploy Infrastructure
```bash
# Deploy the complete PostgreSQL HA cluster
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-postgresql-cluster.yml
```

#### Verify Infrastructure
```bash
# Check ETCD cluster health
ansible etcd -i ansible/inventories/production/hosts.yml -m shell -a "etcdctl endpoint health"

# Check Patroni cluster status
ansible postgres -i ansible/inventories/production/hosts.yml -m uri -a "url=http://localhost:8008/health"

# Check HAProxy status
curl http://<haproxy-ip>:8404/stats
```

### 2. Application Deployment

#### Configure Helm Values
Edit the values file with your configuration:

```bash
vim helm/autobase-api/values.yaml
```

Key configuration items:
- Database connection settings
- Image repository and tag
- Ingress hostname
- Resource limits and requests

#### Deploy Application
```bash
# Deploy to Kubernetes
helm upgrade --install autobase-api ./helm/autobase-api \
  --namespace autobase \
  --create-namespace \
  --values helm/autobase-api/values.yaml

# Check deployment status
kubectl get pods -n autobase
kubectl get services -n autobase
kubectl get ingress -n autobase
```

## Configuration

### Database Configuration

#### Connection Strings
- **Read-Write**: `postgresql://user:pass@haproxy-ip:5000/autobase`
- **Read-Only**: `postgresql://user:pass@haproxy-ip:5001/autobase`

#### HAProxy Ports
- **5000**: Read-write connections (primary preferred)
- **5001**: Read-only connections (replicas only)
- **8404**: Statistics and monitoring

### Kubernetes Configuration

#### Environment Variables
The application exposes the following configuration options:

| Variable | Description | Default |
|----------|-------------|---------|
| `DATABASE_URL` | Primary database connection | - |
| `DATABASE_READ_URL` | Read-only database connection | - |
| `LOG_LEVEL` | Application log level | `info` |
| `METRICS_ENABLED` | Enable Prometheus metrics | `true` |
| `HEALTH_CHECK_ENABLED` | Enable health checks | `true` |

#### Resource Limits
Default resource allocation:
- **CPU**: 250m request, 500m limit
- **Memory**: 256Mi request, 512Mi limit

## Monitoring and Observability

### Health Checks
- **Application**: `/health` endpoint
- **Readiness**: `/ready` endpoint
- **Database**: Patroni API endpoints

### Metrics
- **Application**: Prometheus metrics on port 9090
- **Database**: HAProxy statistics on port 8404
- **ETCD**: Built-in metrics endpoint

### Logging
- **Application**: Structured JSON logs
- **Database**: PostgreSQL logs with rotation
- **Infrastructure**: System logs with logrotate

## Security

### Network Security
- Firewall rules for inter-node communication
- Database encryption in transit (optional)
- Network policies in Kubernetes (optional)

### Authentication
- Database users with limited privileges
- API authentication via JWT tokens
- Secrets management via Kubernetes secrets

### Backup Strategy
- PostgreSQL continuous WAL archiving
- Regular base backups
- ETCD snapshots

## Troubleshooting

### Common Issues

#### Database Connection Issues
```bash
# Check HAProxy status
curl http://<haproxy-ip>:8404/stats

# Test database connection
psql -h <haproxy-ip> -p 5000 -U autobase_user -d autobase

# Check Patroni cluster status
curl http://<postgres-ip>:8008/cluster
```

#### Kubernetes Issues
```bash
# Check pod logs
kubectl logs -n autobase deployment/autobase-api

# Describe pod for events
kubectl describe pod -n autobase <pod-name>

# Check service endpoints
kubectl get endpoints -n autobase
```

#### ETCD Issues
```bash
# Run comprehensive ETCD diagnostics
chmod +x scripts/debug-etcd.sh
./scripts/debug-etcd.sh

# Check ETCD cluster health
etcdctl endpoint health --endpoints=<etcd-ip>:2379

# Check cluster members
etcdctl member list --endpoints=<etcd-ip>:2379

# For detailed troubleshooting, see:
cat docs/ETCD_TROUBLESHOOTING.md
```

## Maintenance

### Rolling Updates
```bash
# Update application
helm upgrade autobase-api ./helm/autobase-api \
  --namespace autobase \
  --values helm/autobase-api/values.yaml

# Update infrastructure
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-postgresql-cluster.yml
```

### Backup Procedures
```bash
# Create PostgreSQL backup
pg_dump -h <haproxy-ip> -p 5000 -U autobase_user autobase > backup.sql

# Create ETCD snapshot
etcdctl snapshot save snapshot.db --endpoints=<etcd-ip>:2379
```

### Scaling
```bash
# Scale application replicas
kubectl scale deployment autobase-api --replicas=5 -n autobase

# Enable autoscaling
helm upgrade autobase-api ./helm/autobase-api \
  --namespace autobase \
  --set autoscaling.enabled=true
```

## Performance Tuning

### Database Optimization
- Connection pooling configuration
- Query optimization
- Index tuning
- Memory allocation

### Application Optimization
- Caching strategies
- Connection limits
- Resource allocation
- Horizontal scaling

## Disaster Recovery

### Failover Procedures
1. Automatic failover via Patroni
2. Manual failover if needed
3. Recovery steps
4. Validation procedures

### Backup Restoration
1. Stop application
2. Restore database
3. Verify data integrity
4. Restart application

## Contributing

1. Fork the repository
2. Create feature branch
3. Make changes
4. Test thoroughly
5. Submit pull request

## Support

For issues and questions:
- Create GitHub issue
- Check troubleshooting guide
- Review logs and metrics
- Contact maintainers

## License

This project is licensed under the Apache License 2.0 - see the LICENSE file for details.