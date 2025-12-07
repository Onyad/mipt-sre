#!/bin/bash

# Скрипт для развертывания Blackbox Exporter в Kubernetes

set -e

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Функция для вывода colored сообщений
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Проверяем наличие kubectl
if ! command -v kubectl &> /dev/null; then
    log_error "kubectl не найден. Пожалуйста, установите kubectl."
    exit 1
fi

# Проверяем наличие helm
if ! command -v helm &> /dev/null; then
    log_error "Helm не найден. Пожалуйста, установите Helm."
    exit 1
fi

# Проверяем контекст Kubernetes
if ! kubectl cluster-info &> /dev/null; then
    log_error "Не удалось подключиться к кластеру Kubernetes."
    exit 1
fi

# Переменные
NAMESPACE=${1:-default}
CHART_PATH="$(dirname "$0")/../helm/blackbox-exporter"
RELEASE_NAME="blackbox-exporter"

log_info "Развертывание Blackbox Exporter в namespace: $NAMESPACE"

# Проверяем существование namespace
if ! kubectl get namespace $NAMESPACE &> /dev/null; then
    log_warn "Namespace $NAMESPACE не существует. Создаю..."
    kubectl create namespace $NAMESPACE
fi

# Добавляем репозиторий prometheus-community (если еще не добавлен)
log_info "Проверка репозитория Helm..."
if ! helm repo list | grep -q "prometheus-community"; then
    log_info "Добавление репозитория prometheus-community..."
    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
    helm repo update
fi

# Проверяем существование релиза
if helm list -n $NAMESPACE | grep -q "$RELEASE_NAME"; then
    log_warn "Релиз $RELEASE_NAME уже существует. Обновляю..."
    helm upgrade $RELEASE_NAME $CHART_PATH --namespace $NAMESPACE --values $CHART_PATH/values.yaml
else
    log_info "Установка нового релиза $RELEASE_NAME..."
    helm install $RELEASE_NAME $CHART_PATH --namespace $NAMESPACE --values $CHART_PATH/values.yaml
fi

# Проверяем статус пода
log_info "Проверка статуса Blackbox Exporter..."
kubectl rollout status deployment/$RELEASE_NAME -n $NAMESPACE --timeout=60s

# Получаем информацию о сервисе
SERVICE_URL=$(kubectl get svc $RELEASE_NAME -n $NAMESPACE -o jsonpath='{.spec.clusterIP}:{.spec.ports[0].port}')

if [ -n "$SERVICE_URL" ] && [ "$SERVICE_URL" != ":" ]; then
    log_info "Blackbox Exporter успешно развернут!"
    log_info "URL сервиса: $SERVICE_URL"
    log_info "Проверка доступности:"
    echo "curl http://$SERVICE_URL/metrics"
    
    # Проверяем метрики
    if curl -s "http://$SERVICE_URL/metrics" | grep -q "prometheus_build_info"; then
        log_info "Метрики доступны!"
    else
        log_warn "Метрики недоступны. Проверьте логи пода:"
        echo "kubectl logs -n $NAMESPACE deployment/$RELEASE_NAME"
    fi
else
    log_error "Не удалось получить URL сервиса"
fi

log_info "Для проверки статуса используйте:"
echo "kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=blackbox-exporter"
echo "kubectl logs -n $NAMESPACE deployment/$RELEASE_NAME"

log_info "Для доступа к Blackbox Exporter извне кластера:"
echo "kubectl port-forward -n $NAMESPACE svc/$RELEASE_NAME 9115:9115"
echo "Затем откройте http://localhost:9115"