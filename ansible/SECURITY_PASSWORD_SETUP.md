# Безопасная настройка паролей PostgreSQL

## Проблема

В исходной конфигурации были найдены следующие проблемы с паролями:

1. **Жестко закодированные пароли** в шаблоне `patroni.yml.j2`
2. **Отсутствие переменной** `admin_password` в конфигурации
3. **Небезопасные пароли по умолчанию**

## Исправления

### 1. Добавлены переменные в `group_vars/postgres.yml`:

```yaml
# Database credentials (ВАЖНО: замените на безопасные пароли в production!)
postgres_password: "SecurePostgresPass123!"
replicator_password: "SecureReplicatorPass123!"
admin_password: "SecureAdminPass123!"
```

**Примечание:** Переменные вынесены в `group_vars/postgres.yml` вместо `group_vars/all.yml`, так как они относятся конкретно к PostgreSQL-ролям и будут доступны только для хостов в группе `postgres`.

### 2. Обновлен шаблон `patroni.yml.j2`:

Теперь все пароли используют переменные Ansible вместо жестко закодированных значений.

## Рекомендации по безопасности

### Для Production среды:

1. **Замените пароли по умолчанию** на уникальные, сложные пароли
2. **Используйте Ansible Vault** для шифрования паролей:
   ```bash
   ansible-vault encrypt group_vars/all.yml
   ```
3. **Создайте отдельные пароли** для каждой среды (dev/staging/prod)
4. **Регулярно меняйте пароли** согласно политике безопасности

### Пример создания безопасных паролей:

```bash
# Генерация случайных паролей
openssl rand -base64 32
# или
pwgen -s 16 1
```

### Пример использования Ansible Vault:

```bash
# Шифрование файла с паролями
ansible-vault encrypt inventories/production/group_vars/postgres.yml

# Редактирование зашифрованного файла
ansible-vault edit inventories/production/group_vars/postgres.yml

# Запуск playbook с vault паролем
ansible-playbook -i inventories/production deploy-postgresql-cluster.yml --ask-vault-pass
```

## Пользователи PostgreSQL

Конфигурация создает следующих пользователей:

1. **postgres** - суперпользователь с паролем `{{ postgres_password }}`
2. **replicator** - пользователь для репликации с паролем `{{ replicator_password }}`
3. **admin** - административный пользователь с правами createrole/createdb и паролем `{{ admin_password }}`

## Проверка конфигурации

После применения изменений:

1. Убедитесь, что все пароли правильно подставляются в шаблон
2. Проверьте подключение к PostgreSQL с новыми паролями
3. Проверьте работу репликации

```bash
# Проверка подключения
psql -h <host> -p 5432 -U postgres -d postgres
psql -h <host> -p 5432 -U admin -d postgres