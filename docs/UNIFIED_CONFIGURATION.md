# Единая конфигурация проекта

## Обзор

Раньше у нас были дублирующиеся переменные в Ansible `group_vars` и Helm `values.yaml`. Теперь мы создали единую конфигурацию в `config/common.yml` которая используется обоими инструментами.

## Структура

```
mfti-autobase/
├── config/
│   └── common.yml              # 🎯 ЕДИНЫЙ ИСТОЧНИК ПРАВДЫ
├── ansible/
│   ├── group_vars/
│   │   ├── all.yml             # Ссылается на common.yml
│   │   ├── etcd.yml            # ETCD специфичные настройки
│   │   ├── postgres.yml        # PostgreSQL специфичные настройки
│   │   └── haproxy.yml         # HAProxy специфичные настройки
│   └── inventories/
│       └── production/
│           └── hosts.yml       # Только IP адреса и порты
└── helm/
    └── autobase-api/
        └── values.yaml         # Генерируется из common.yml
```

## 🎯 Единый источник правды: `config/common.yml`

Содержит ВСЕ настройки проекта:

```yaml
# ============================================
# КЛАСТЕРНЫЕ НАСТРОЙКИ
# ============================================
cluster_name: "postgresql-cluster"

# ============================================
# ВЕРСИИ ПО
# ============================================
versions:
  etcd: "3.5.9"
  postgresql: "15"
  patroni: "3.0.4"
  api: "latest"

# ============================================
# СЕТЕВЫЕ НАСТРОЙКИ
# ============================================
network:
  etcd_peer_port: 2380
  etcd_client_port: 2379
  postgresql_port: 5432
  haproxy_stats_port: 8404
  haproxy_pg_master_port: 5000
  haproxy_pg_replica_port: 5001
  api_port: 8080

# ============================================
# СЕРВЕРЫ
# ============================================
servers:
  haproxy:
    host: "77.105.182.79"
    port: 34022
  # ... остальные серверы

# ============================================
# БАЗА ДАННЫХ
# ============================================
database:
  name: "autobase"
  app_username: "autobase_user"
  app_password: "autobase_password"
  connection:
    host: "{{ servers.haproxy.host }}"
    master_port: "{{ network.haproxy_pg_master_port }}"
    replica_port: "{{ network.haproxy_pg_replica_port }}"

# ============================================
# ПРИЛОЖЕНИЕ
# ============================================
application:
  name: "autobase-api"
  repository: "ghcr.io/ldest/mfti-course/api"
  replicas: 2
  ingress:
    host: "autobase-student14.k8s.local"
    class_name: "nginx-ingress"
  env:
    - name: DATABASE_URL
      value: "postgresql://$(DB_USER):$(DB_PASSWORD)@$(DB_HOST):$(DB_PORT)/$(DB_NAME)"
    # ... остальные переменные

# ============================================
# РЕСУРСЫ
# ============================================
resources:
  api:
    limits:
      cpu: "500m"
      memory: "512Mi"
    requests:
      cpu: "250m"
      memory: "256Mi"
```

## 🔄 Как это работает

### 1. Ansible использует переменные напрямую

```yaml
# ansible/group_vars/all.yml
cluster_name: "postgresql-cluster"
etcd_version: "3.5.9"
postgresql_version: "15"
# ... берет значения из common.yml
```

### 2. Helm генерирует values.yaml автоматически

```bash
# Генерируем Helm values из общей конфигурации
./scripts/generate-helm-values.sh
```

Скрипт читает `config/common.yml` и создает `helm/autobase-api/values.yaml` с правильными значениями.

## 🚀 Преимущества

### ✅ До (было):
- **Дублирование**: одинаковые значения в 3+ файлах
- **Риск ошибок**: изменил в одном месте, забыл в другом
- **Сложность**: трудно понять где "правда"
- **Синхронизация**: ручное обновление нескольких файлов

```yaml
# ansible/group_vars/haproxy.yml
haproxy_pg_master_port: 5000

# helm/autobase-api/values.yaml  
database:
  masterPort: 5000  # ❌ ДУБЛИРОВАНИЕ!
```

### ✅ После (стало):
- **Единый источник**: только `config/common.yml`
- **Автоматизация**: скрипт генерирует Helm values
- **Простота**: изменил в одном месте → везде обновлено
- **Надежность**: нет человеческих ошибок

```yaml
# config/common.yml
network:
  haproxy_pg_master_port: 5000  # ✅ ЕДИНСТВЕННОЕ МЕСТО!

# Автоматически генерируется в Helm values
```

## 📋 Использование

### 1. Изменить конфигурацию

```bash
# Редактируем единственный файл
vim config/common.yml
```

### 2. Сгенерировать Helm values

```bash
# Генерируем values.yaml из common.yml
./scripts/generate-helm-values.sh
```

### 3. Развернуть

```bash
# Развернуть инфраструктуру
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-all.yml

# Развернуть API
./scripts/deploy-api.sh
```

## 🛠️ Скрипты

### `scripts/generate-helm-values.sh`

Генерирует `helm/autobase-api/values.yaml` из `config/common.yml`:

```bash
./scripts/generate-helm-values.sh
```

**Требования:**
- `yq` для парсинга YAML
- `config/common.yml` должен существовать

## 📖 Структура переменных

| Категория | Что содержит | Пример |
|-----------|-------------|---------|
| **versions** | Версии ПО | `etcd: "3.5.9"` |
| **network** | Порты и сеть | `haproxy_pg_master_port: 5000` |
| **servers** | IP адреса серверов | `haproxy.host: "77.105.182.79"` |
| **database** | Настройки БД | `name: "autobase"` |
| **application** | Настройки API | `replicas: 2` |
| **resources** | Лимиты ресурсов | `cpu: "500m"` |

## 🎯 Результат

Теперь у вас есть:
- ✅ **Один файл** для всех настроек
- ✅ **Автоматическая генерация** Helm values
- ✅ **Никакого дублирования**
- ✅ **Простота поддержки**
- ✅ **Надежность**

Изменили порт в `config/common.yml` → запустили скрипт → везде обновлено! 🚀