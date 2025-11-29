# Развертывание с ограниченными правами Kubernetes

## 🚨 Проблема

У вас ограниченные права в Kubernetes:
```
Error from server (Forbidden): nodes is forbidden: User "system:serviceaccount:sre-cource-student-14:student14" cannot list resource "nodes" in API group "" at the cluster scope
```

## ✅ Решение

Мы адаптировали Helm chart для работы с ограниченными правами:

### 🔧 Что изменилось:

1. **Service Account**: Используем существующий `student14`
2. **Удалены кластерные ресурсы**:
   - ❌ HPA (Horizontal Pod Autoscaler) - требует metrics API
   - ❌ PDB (Pod Disruption Budget) - требует кластерных прав
   - ❌ ServiceMonitor - требует Prometheus оператора
3. **NodeSelector/Affinity**: Пустые значения

### 📁 Структура Helm chart (только namespace ресурсы):

```
helm/autobase-api/templates/
├── deployment.yaml      # ✅ Поды в namespace
├── service.yaml         # ✅ Service в namespace  
├── ingress.yaml         # ✅ Ingress в namespace
├── secret.yaml          # ✅ Secrets в namespace
└── serviceaccount.yaml  # ✅ ServiceAccount в namespace
```

## 🚀 Развертывание

### 1. Проверьте текущий контекст:
```bash
kubectl config current-context
# Должно быть: student14@kubernetes
```

### 2. Проверьте доступные ресурсы:
```bash
# Это работает (уровень namespace)
kubectl get pods -n sre-cource-student-14
kubectl get services -n sre-cource-student-14
kubectl get ingress -n sre-cource-student-14

# Это НЕ работает (уровень кластера)
kubectl get nodes  # ❌ Forbidden
kubectl get clusterroles  # ❌ Forbidden
```

### 3. Разверните API:
```bash
# Сгенерировать конфигурацию
./scripts/generate-helm-values.sh

# Развернуть
./scripts/deploy-api.sh
```

### 4. Проверьте развертывание:
```bash
# Проверить поды
kubectl get pods -n sre-cource-student-14

# Проверить сервис
kubectl get svc -n sre-cource-student-14

# Проверить ingress
kubectl get ingress -n sre-cource-student-14

# Логи пода
kubectl logs -n sre-cource-student-14 -l app.kubernetes.io/name=autobase-api
```

## 🔍 Тестирование API

### 1. Port forward (для локального тестирования):
```bash
# Получить имя сервиса
SVC_NAME=$(kubectl get svc -n sre-cource-student-14 -l app.kubernetes.io/name=autobase-api -o jsonpath='{.items[0].metadata.name}')

# Port forward
kubectl port-forward -n sre-cource-student-14 svc/$SVC_NAME 8080:8080 &

# Тестировать
curl http://localhost:8080/health
curl http://localhost:8080/ready

# Остановить
pkill -f 'kubectl port-forward'
```

### 2. Через Ingress (если внешний IP доступен):
```bash
# Получить ingress
kubectl get ingress -n sre-cource-student-14

# Если есть внешний IP
curl http://autobase-student14.k8s.local/health
```

## ⚠️ Ограничения

Что НЕ будет работать с ограниченными правами:

- ❌ **Автомасштабирование** (HPA) - нет доступа к metrics API
- ❌ **Pod Disruption Budgets** - нет кластерных прав
- ❌ **NodeSelector/Affinity** - нет доступа к информации о нодах
- ❌ **Cluster-wide мониторинг** - нет кластерных прав

Что БУДЕТ работать:

- ✅ **Deployment** - поды в namespace
- ✅ **Service** - сетевые сервисы в namespace  
- ✅ **Ingress** - внешний доступ через ingress
- ✅ **Secrets** - секреты в namespace
- ✅ **ConfigMaps** - конфигурация в namespace

## 🎯 Результат

У вас будет полностью рабочее API приложение:
- ✅ Развернуто в вашем namespace `sre-cource-student-14`
- ✅ Использует ваш service account `student14`
- ✅ Подключено к PostgreSQL через HAProxy
- ✅ Доступно через Ingress
- ✅ Работает с ограниченными правами

Приложение будет функционально, просто без продвинутых Kubernetes фичей, которые требуют кластерных прав.