# Управление секретами в проекте MFTI Autobase

## Обзор

Этот документ описывает, как управлять секретами (паролями, токенами и другими чувствительными данными) в проекте MFTI Autobase с использованием Ansible Vault и Kubernetes Secrets.

## Архитектура управления секретами

```
config/common.yml          → Общая конфигурация (без паролей)
                            ↓
ansible/group_vars/vault.yml → Зашифрованные пароли (Ansible Vault)
                            ↓
Kubernetes Secrets         → Секреты в кластере Kubernetes
                            ↓
Helm Charts               → Деплоймент приложения с секретами
```

## Файлы конфигурации

### 1. `config/common.yml`
- **Назначение**: Общая конфигурация для всех компонентов
- **Содержимое**: Настройки приложения, сетевые параметры, имена пользователей
- **ВАЖНО**: Не содержит паролей в открытом виде

### 2. `ansible/inventories/production/group_vars/vault.yml`
- **Назначение**: Хранение зашифрованных паролей
- **Содержимое**: Все чувствительные данные (пароли, токены)
- **Статус**: Зашифрован с помощью Ansible Vault

### 3. `helm/backend/values.yaml`
- **Назначение**: Конфигурация Helm чарта
- **Содержимое**: Настройки деплоймента, ссылки на Kubernetes Secrets
- **ВАЖНО**: Не содержит паролей в открытом виде

## Использование скриптов

### `scripts/manage-secrets.sh`

Основной скрипт для управления секретами.

#### Команды:

```bash
# Сгенерировать безопасный пароль
./scripts/manage-secrets.sh generate-password

# Зашифровать vault файл
./scripts/manage-secrets.sh encrypt-vault

# Редактировать vault файл
./scripts/manage-secrets.sh edit-vault

# Синхронизировать секреты в Kubernetes
./scripts/manage-secrets.sh sync-to-k8s
```

### `scripts/generate-helm-values.sh`

Скрипт для генерации Helm значений из общей конфигурации.

```bash
# Сгенерировать Helm values
./scripts/generate-helm-values.sh
```

## Пошаговое руководство

### 1. Первоначальная настройка

```bash
# 1. Сгенерируйте новые пароли
./scripts/manage-secrets.sh generate-password

# 2. Отредактируйте vault файл с новыми паролями
./scripts/manage-secrets.sh edit-vault

# 3. Зашифруйте vault файл
./scripts/manage-secrets.sh encrypt-vault
```

### 2. Деплоймент инфраструктуры

```bash
# 1. Деплой PostgreSQL с Ansible (использует vault)
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/postgresql.yml

# 2. Синхронизируйте секреты в Kubernetes
./scripts/manage-secrets.sh sync-to-k8s

# 3. Деплойте приложение с Helm
helm upgrade --install mfti-backend ./helm/backend --namespace sre-cource-student-14
```

### 3. Обновление паролей

```bash
# 1. Отредактируйте vault файл
./scripts/manage-secrets.sh edit-vault

# 2. Переподключитесь к vault (введите пароль)
# 3. Измените необходимые пароли
# 4. Сохраните и закройте редактор

# 4. Синхронизируйте в Kubernetes
./scripts/manage-secrets.sh sync-to-k8s

# 5. Перезапустите приложение (если необходимо)
kubectl rollout restart deployment/mfti-backend -n sre-cource-student-14
```

## Безопасность

### ✅ Что мы исправили:

1. **Убрали пароли из открытых файлов**
   - Раньше: `postgres_password: "SecurePostgresPass123!"` в открытом виде
   - Теперь: `postgres_password: "{{ vault_postgres_password }}"` из зашифрованного vault

2. **Централизовали конфигурацию**
   - Раньше: Дублирование настроек в разных файлах
   - Теперь: Единая конфигурация в `config/common.yml`

3. **Используем Kubernetes Secrets**
   - Раньше: Пароли в Helm values в открытом виде
   - Теперь: Ссылки на Kubernetes Secrets

### 🔒 Рекомендации по безопасности:

1. **Регулярно меняйте пароли**
   ```bash
   ./scripts/manage-secrets.sh generate-password
   ```

2. **Ограничьте доступ к vault файлу**
   ```bash
   chmod 600 ansible/inventories/production/group_vars/vault.yml
   ```

3. **Используйте сложные пароли**
   - Минимум 25 символов
   - Включайте буквы, цифры, символы

4. **Не храните пароль от vault в Git**
   - Используйте переменные окружения или менеджер паролей

5. **Регулярно проверяйте доступы**
   ```bash
   kubectl get secrets -n sre-cource-student-14
   ```

## Структура секретов

### Ansible Vault переменные:

```yaml
vault_postgres_password: "your-secure-password-here"
vault_replicator_password: "your-replicator-password-here"
vault_admin_password: "your-admin-password-here"
```

### Kubernetes Secrets:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: mfti-backend-secrets
type: Opaque
data:
  database-password: <base64-encoded-password>
  database-connection-string: <base64-encoded-connection-string>
```

## Troubleshooting

### Проблема: "Vault password required"

**Решение:** Убедитесь, что вы правильно вводите пароль от Ansible Vault.

### Проблема: "Secret not found"

**Решение:** Запустите синхронизацию секретов:
```bash
./scripts/manage-secrets.sh sync-to-k8s
```

### Проблема: "Permission denied"

**Решение:** Проверьте права доступа к файлам:
```bash
chmod 600 ansible/inventories/production/group_vars/vault.yml
chmod +x scripts/manage-secrets.sh
```

## Лучшие практики

1. **Используйте разные пароли для разных окружений**
2. **Регулярно создавайте бэкапы vault файла**
3. **Документируйте процесс восстановления доступа**
4. **Используйте 2FA для доступа к системам**
5. **Мониторьте доступы к секретам**

## Контакты

Если у вас есть вопросы по управлению секретами, обратитесь к DevOps команде.