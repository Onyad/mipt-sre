# 🚨 ВАЖНО: Обновление системы управления секретами

## Что было исправлено:

### ❌ Проблемы (старая версия):
1. **Пароли в открытом виде**: `postgres_password: "SecurePostgresPass123!"`
2. **Дублирование данных**: Одни и те же пароли в нескольких файлах
3. **Отсутствие централизации**: Настройки разбросаны по разным файлам

### ✅ Решения (новая версия):
1. **Ansible Vault**: Пароли зашифрованы и хранятся в `vault.yml`
2. **Централизованная конфигурация**: Все настройки в `config/common.yml`
3. **Kubernetes Secrets**: Безопасная передача секретов в приложение

## 🚀 Быстрый старт

### 1. Настройка Ansible Vault
```bash
# Сгенерировать новые пароли
./scripts/manage-secrets.sh generate-password

# Отредактировать vault файл
./scripts/manage-secrets.sh edit-vault

# Зашифровать vault
./scripts/manage-secrets.sh encrypt-vault
```

### 2. Деплоймент
```bash
# Деплой инфраструктуры
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-all.yml

# Синхронизировать секреты в Kubernetes
./scripts/manage-secrets.sh sync-to-k8s

# Деплой приложения
./scripts/deploy-application-simple.sh
```

## 📁 Новая структура файлов

```
mfti-autobase/
├── config/
│   └── common.yml              # 🆕 Общая конфигурация (без паролей)
├── ansible/inventories/production/group_vars/
│   ├── vault.yml               # 🆕 Зашифрованные пароли
│   ├── postgres.yml            # ✅ Обновлен (использует vault)
│   └── all.yml                 # ✅ Обновлен
├── helm/backend/
│   ├── values.yaml             # ✅ Обновлен (использует secrets)
│   └── templates/
│       └── secret.yaml         # 🆕 Kubernetes Secret шаблон
├── scripts/
│   ├── manage-secrets.sh       # 🆕 Управление секретами
│   └── generate-helm-values.sh # ✅ Обновлен
└── docs/
    └── SECRETS_MANAGEMENT.md   # 🆕 Подробная документация
```

## ⚠️ Важные изменения

### 1. Переменные окружения
- **Раньше**: `Password=SecurePostgresPass123!` в открытом виде
- **Теперь**: `valueFrom.secretKeyRef` с ссылкой на Kubernetes Secret

### 2. Ansible переменные
- **Раньше**: `postgres_password: "SecurePostgresPass123!"`
- **Теперь**: `postgres_password: "{{ vault_postgres_password }}"`

### 3. Helm конфигурация
- **Раньше**: Пароли в `values.yaml`
- **Теперь**: Секреты в Kubernetes Secrets

## 🔧 Полезные команды

```bash
# Управление секретами
./scripts/manage-secrets.sh help

# Генерация Helm values
./scripts/generate-helm-values.sh

# Проверка статуса секретов
kubectl get secrets -n sre-cource-student-14

# Просмотр vault (требует пароль)
ansible-vault view ansible/inventories/production/group_vars/vault.yml
```

## 📚 Документация

Подробная документация доступна в [`docs/SECRETS_MANAGEMENT.md`](docs/SECRETS_MANAGEMENT.md)

## 🔄 Миграция со старой версии

1. **Сохраните текущие пароли** (если они вам нужны)
2. **Запустите новый процесс настройки** (см. "Быстрый старт")
3. **Обновите скрипты деплоймента** для использования новых переменных
4. **Протестируйте деплоймент** в тестовом окружении

## 🛡️ Безопасность

- ✅ Пароли зашифрованы с помощью Ansible Vault
- ✅ Используются Kubernetes Secrets
- ✅ Централизованная конфигурация
- ✅ Автоматическая генерация безопасных паролей
- ✅ Скрипты для управления секретами

---

**Важно**: Не храните пароль от Ansible Vault в Git! Используйте переменные окружения или менеджер паролей.