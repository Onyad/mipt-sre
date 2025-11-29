# Руководство по развертыванию MFTI Autobase

## Обзор

Это минимальная рабочая версия для развертывания PostgreSQL кластера с Patroni и API приложения.

## Архитектура

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   ETCD Cluster  │    │ PostgreSQL +    │    │     HAProxy     │
│   (3 nodes)     │◄──►│   Patroni        │◄──►│   Load Balancer │
│                 │    │   (3 nodes)     │    │                 │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                                        │
                                                        ▼
                                              ┌─────────────────┐
                                              │ Kubernetes API  │
                                              │   (Helm Chart)  │
                                              └─────────────────┘
```

## Шаг 1: Развертывание инфраструктуры

### 1.1 Подготовка серверов

Убедитесь, что у вас есть 6 VM с Ubuntu:
- 3 ETCD ноды (порты 34022-34024)
- 3 PostgreSQL ноды (порты 34025-34027)
- 1 HAProxy нода (порт 34028)

### 1.2 Развертывание с помощью Ansible

```bash
# Перейдите в директорию проекта
cd mfti-autobase

# Запустите развертывание инфраструктуры
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-all.yml
```

### 1.3 Проверка инфраструктуры

```bash
# Проверьте ETCD кластер
ssh -p 34022 ubuntu@127.0.0.1 "etcdctl cluster-health"

# Проверьте PostgreSQL кластер
ssh -p 34025 ubuntu@127.0.0.1 "patronictl list"

# Проверьте HAProxy статистику
curl http://127.0.0.1:34028:8404/stats
```

## Шаг 2: Развертывание API

### 2.1 Требования

- Kubernetes кластер с ingress-nginx
- Helm 3.x
- kubectl

### 2.2 Развертывание API

```bash
# Сделайте скрипт исполняемым
chmod +x scripts/deploy-api.sh

# Запустите развертывание
./scripts/deploy-api.sh
```

### 2.3 Проверка API

```bash
# Проверьте поды
kubectl get pods -n autobase

# Проверьте ingress
kubectl get ingress -n autobase

# Тестирование API
curl http://autobase-student14.k8s.local/health
curl http://autobase-student14.k8s.local/ready
```

## Шаг 3: Тестирование функциональности

### 3.1 Проверка подключения к базе данных

```bash
# Проверьте подключение через HAProxy (master)
psql -h 127.0.0.1 -p 5000 -U autobase_user -d autobase

# Проверьте подключение через HAProxy (replica)
psql -h 127.0.0.1 -p 5001 -U autobase_user -d autobase
```

### 3.2 Тестирование API эндпоинтов

```bash
# Получение списка автомобилей
curl http://autobase-student14.k8s.local/cars

# Создание нового автомобиля
curl -X POST http://autobase-student14.k8s.local/cars \
  -H "Content-Type: application/json" \
  -d '{"make": "Tesla", "model": "Model 3", "year": 2023, "price": 45000}'

# Получение списка пользователей
curl http://autobase-student14.k8s.local/users
```

## Файлы конфигурации

### Ansible переменные

- `ansible/group_vars/all.yml` - глобальные настройки
- `ansible/group_vars/etcd.yml` - настройки ETCD
- `ansible/group_vars/postgres.yml` - настройки PostgreSQL
- `ansible/group_vars/haproxy.yml` - настройки HAProxy

### Helm chart

- `helm/autobase-api/values.yaml` - настройки Kubernetes deployment
- `helm/autobase-api/templates/` - Kubernetes манифесты

## Устранение проблем

### 1. ETCD не стартует

```bash
# Проверьте логи
ssh -p 34022 ubuntu@127.0.0.1 "sudo journalctl -u etcd -f"

# Проверьте конфигурацию
ssh -p 34022 ubuntu@127.0.0.1 "sudo cat /etc/etcd/etcd.yml"
```

### 2. Patroni не может подключиться к ETCD

```bash
# Проверьте сетевую доступность
ssh -p 34025 ubuntu@127.0.0.1 "telnet 127.0.0.1 2379"

# Проверьте логи Patroni
ssh -p 34025 ubuntu@127.0.0.1 "sudo journalctl -u patroni -f"
```

### 3. API не может подключиться к базе данных

```bash
# Проверьте HAProxy
curl http://127.0.0.1:34028:8404/stats

# Проверьте подключение к базе
kubectl exec -it -n autobase deployment/autobase-api -- psql $DATABASE_URL
```

### 4. Ingress не работает

```bash
# Проверьте ingress controller
kubectl get pods -n ingress-nginx

# Проверьте ingress правила
kubectl describe ingress autobase-api -n autobase
```

## Мониторинг

### 1. HAProxy статистика

```bash
curl http://127.0.0.1:34028:8404/stats
```

### 2. Patroni статус

```bash
ssh -p 34025 ubuntu@127.0.0.1 "patronictl list"
```

### 3. Kubernetes поды

```bash
kubectl get pods -n autobase -w
```

## Резервное копирование

### 1. PostgreSQL backup

```bash
# Создайте backup через master
pg_dump -h 127.0.0.1 -p 5000 -U autobase_user autobase > backup.sql
```

### 2. ETCD backup

```bash
# Создайте snapshot ETCD
ETCDCTL_API=3 etcdctl snapshot save snapshot.db \
  --endpoints=127.0.0.1:2379
```

## Масштабирование

### 1. Добавление PostgreSQL реплики

1. Добавьте новый хост в inventory
2. Запустите playbook для новой ноды
3. Обновите HAProxy конфигурацию

### 2. Масштабирование API

```bash
# Измените количество реплик в values.yaml
helm upgrade autobase-api ./helm/autobase-api \
  --namespace autobase \
  --set replicaCount=3