# Простое развертывание для ограниченных прав

## 🚨 Проблема

У вас очень ограниченные права в Kubernetes:
- ❌ `kubectl cluster-info` - Forbidden
- ❌ `kubectl get nodes` - Forbidden  
- ❌ Любые кластерные команды - Forbidden

## ✅ Решение - минимизированные скрипты

Создал ультра-простые скрипты без проверок кластера:

### 📁 Скрипты:

1. **`deploy-all-simple.sh`** - Полное развертывание (инфраструктура + приложение)
2. **`deploy-infrastructure-simple.sh`** - Только инфраструктура (Ansible)
3. **`deploy-api-simple.sh`** - Только API (Helm)
4. **`deploy-application-simple.sh`** - Только приложение (Helm) - аналог deploy-api-simple.sh

## 🚀 Использование

### Вариант 1: Полное развертывание (рекомендуется)

```bash
# Один скрипт для всего
./scripts/deploy-all-simple.sh
```

**Что делает:**
1. 🏗️ Развертывает ETCD + PostgreSQL + HAProxy через Ansible
2. 🚀 Развертывает API в Kubernetes через Helm
3. ✅ Показывает команды для проверки

### Вариант 2: По шагам

```bash
# Шаг 1: Инфраструктура (база данных)
./scripts/deploy-infrastructure-simple.sh

# Шаг 2: Приложение (API)
./scripts/deploy-api-simple.sh
# или
./scripts/deploy-application-simple.sh
```

## 🔍 Проверка результата

```bash
# Проверить поды (работает)
kubectl get pods -n sre-cource-student-14

# Проверить сервисы (работает)
kubectl get svc -n sre-cource-student-14

# Проверить ingress (работает)
kubectl get ingress -n sre-cource-student-14

# Проверить ноды (НЕ работает - Forbidden)
kubectl get nodes  # ❌ Forbidden - и это нормально!
```

## 🧪 Тестирование API

```bash
# Port forward для локального теста
kubectl port-forward -n sre-cource-student-14 svc/autobase-api 8080:8080 &

# Тестировать
curl http://localhost:8080/health
curl http://localhost:8080/ready

# Остановить port-forward
pkill -f 'kubectl port-forward'
```

## 📋 Содержимое скриптов

### `deploy-all-simple.sh` (40 строк)
```bash
#!/bin/bash
set -e

echo "🚀 DEPLOY ALL - Simple Version"

# Step 1: Infrastructure
echo "📦 Step 1: Deploy Infrastructure"
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-all.yml

# Step 2: API
echo "📦 Step 2: Deploy API"
helm upgrade --install autobase-api ./helm/autobase-api \
    --namespace sre-cource-student-14 \
    --create-namespace

echo "🎉 DEPLOYMENT COMPLETED!"
```

### `deploy-infrastructure-simple.sh` (21 строка)
```bash
#!/bin/bash
set -e

echo "🏗️ Deploying Infrastructure with Ansible"
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-all.yml
echo "✅ Infrastructure deployed!"
```

### `deploy-api-simple.sh` (24 строки)
```bash
#!/bin/bash
set -e

echo "🚀 Deploying API to Kubernetes"
helm upgrade --install autobase-api ./helm/autobase-api \
    --namespace sre-cource-student-14 \
    --create-namespace
echo "✅ Deployment completed!"
```

### `deploy-application-simple.sh` (15 строк)
```bash
#!/bin/bash
set -e

echo "🚀 Deploying Application to Kubernetes (Simple Version)"
helm upgrade --install autobase-api ./helm/autobase-api \
    --namespace sre-cource-student-14 \
    --create-namespace
echo "✅ Application deployed successfully!"
```

## ⚡ Преимущества простых скриптов

- ✅ **Никаких проверок кластера** - нет `kubectl cluster-info`
- ✅ **Никаких проверок нод** - нет `kubectl get nodes`
- ✅ **Минимум зависимостей** - только Ansible и Helm
- ✅ **Быстрое выполнение** - без лишних проверок
- ✅ **Работает с вашими правами** - только namespace операции

## 🎯 Что нужно для работы

### Для инфраструктуры:
- ✅ Ansible
- ✅ SSH доступ к серверам (порт 34022-34027)

### Для API:
- ✅ Helm
- ✅ kubectl с доступом к namespace `sre-cource-student-14`
- ✅ Rights в namespace (уже есть)

## 🚨 Что НЕ нужно

- ❌ Admin права в Kubernetes
- ❌ Доступ к кластерным ресурсам
- ❌ Возможность выполнять `kubectl get nodes`
- ❌ Доступ к metrics API

## 🎉 Результат

После выполнения `./scripts/deploy-all-simple.sh` у вас будет:

1. **ETCD кластер** (3 ноды) - работает на портах 34025-34027
2. **PostgreSQL + Patroni** (3 ноды) - работает на портах 34023-34024  
3. **HAProxy** (1 нода) - работает на порту 34028
4. **API приложение** - развернуто в Kubernetes namespace `sre-cource-student-14`
5. **Внешний доступ** - через Ingress

Все работает с вашими ограниченными правами! 🚀