# Инструкции по настройке для серверов Student14

## Обзор конфигурации

Ваша инфраструктура использует следующие серверы:

| Имя | IP:Порт | Роль | Назначение |
|-----|---------|------|------------|
| student-14-vm-1 | 77.105.182.79:34022 | HAProxy | Балансировщик нагрузки для PostgreSQL |
| student-14-vm-2 | 77.105.182.79:34023 | PostgreSQL 1 | Основной узел базы данных (master) |
| student-14-vm-3 | 77.105.182.79:34024 | PostgreSQL 2 | Реплика базы данных |
| student-14-vm-4 | 77.105.182.79:34025 | ETCD 1 | Узел кластера ETCD |
| student-14-vm-5 | 77.105.182.79:34026 | ETCD 2 | Узел кластера ETCD |
| student-14-vm-6 | 77.105.182.79:34027 | ETCD 3 | Узел кластера ETCD |

## Предварительные требования

### 1. SSH доступ
Убедитесь, что у вас есть SSH доступ ко всем серверам:
```bash
ssh -p 34022 Onyad@77.105.182.79  # HAProxy
ssh -p 34023 Onyad@77.105.182.79  # PostgreSQL 1
ssh -p 34024 Onyad@77.105.182.79  # PostgreSQL 2
ssh -p 34025 Onyad@77.105.182.79  # ETCD 1
ssh -p 34026 Onyad@77.105.182.79  # ETCD 2
ssh -p 34027 Onyad@77.105.182.79  # ETCD 3
```

### 2. SSH ключ
Убедитесь, что SSH ключ `~/.ssh/sre` существует и имеет правильные права:
```bash
chmod 600 ~/.ssh/sre
```

### 3. Установка Ansible
```bash
pip install ansible
# или
sudo apt-get install ansible
```

## Развертывание инфраструктуры

### 1. Быстрое развертывание (рекомендуется)
Используйте скрипт полного развертывания:
```bash
cd mfti-autobase
chmod +x scripts/*.sh
./scripts/deploy-all.sh
```

### 2. Пошаговое развертывание

#### Шаг 1: Развертывание инфраструктуры
```bash
./scripts/deploy-infrastructure.sh
```

#### Шаг 2: Развертывание приложения (требуется Kubernetes кластер)
```bash
./scripts/deploy-application.sh
```

## Проверка развертывания

### 1. Проверка ETCD кластера
```bash
ansible etcd -i ansible/inventories/production/hosts.yml -m shell -a "ETCDCTL_API=3 /usr/local/bin/etcdctl --endpoints=http://localhost:2379 endpoint health"
```

### 2. Проверка PostgreSQL + Patroni
```bash
ansible postgres -i ansible/inventories/production/hosts.yml -m uri -a "url=http://localhost:8008/health"
```

### 3. Проверка HAProxy
```bash
# Статистика HAProxy
curl http://77.105.182.79:8404/stats

# Проверка портов базы данных
telnet 77.105.182.79 5000  # Master
telnet 77.105.182.79 5001  # Replica
```

## Подключение к базе данных

### Строка подключения для приложения
```
# Read-Write (основная база)
postgresql://autobase_user:PASSWORD@77.105.182.79:5000/autobase

# Read-Only (реплики)
postgresql://autobase_user:PASSWORD@77.105.182.79:5001/autobase
```

### Прямое подключение к узлам PostgreSQL
```bash
# Основной узел (через HAProxy)
psql -h 77.105.182.79 -p 5000 -U autobase_user -d autobase

# Реплики (через HAProxy)
psql -h 77.105.182.79 -p 5001 -U autobase_user -d autobase
```

## Мониторинг

### 1. HAProxy статистика
- URL: http://77.105.182.79:8404/stats
- Показывает состояние всех узлов PostgreSQL

### 2. Patroni API
- Основной узел: http://77.105.182.79:34023/api/v1/cluster
- Реплика: http://77.105.182.79:34024/api/v1/cluster

### 3. ETCD кластер
```bash
# Проверка здоровья
etcdctl endpoint health --endpoints=77.105.182.79:34025,77.105.182.79:34026,77.105.182.79:34027

# Список узлов
etcdctl member list --endpoints=77.105.182.79:34025,77.105.182.79:34026,77.105.182.79:34027
```

## Управление

### Перезапуск сервисов
```bash
# ETCD
ansible etcd -i ansible/inventories/production/hosts.yml -m systemd -a "name=etcd state=restarted"

# PostgreSQL + Patroni
ansible postgres -i ansible/inventories/production/hosts.yml -m systemd -a "name=patroni state=restarted"

# HAProxy
ansible haproxy -i ansible/inventories/production/hosts.yml -m systemd -a "name=haproxy state=restarted"
```

### Просмотр логов
```bash
# ETCD логи
ansible etcd-1 -i ansible/inventories/production/hosts.yml -m shell -a "tail -f /var/log/etcd/etcd.log"

# Patroni логи
ansible postgres-1 -i ansible/inventories/production/hosts.yml -m shell -a "tail -f /var/log/patroni/patroni.log"

# PostgreSQL логи
ansible postgres-1 -i ansible/inventories/production/hosts.yml -m shell -a "tail -f /var/log/postgresql/postgresql-15-main.log"

# HAProxy логи
ansible haproxy-1 -i ansible/inventories/production/hosts.yml -m shell -a "tail -f /var/log/haproxy/haproxy.log"
```

## Безопасность

### 1. Файрвол
Убедитесь, что следующие порты открыты между серверами:
- ETCD: 2379, 2380
- PostgreSQL: 5432
- Patroni: 8008
- HAProxy: 5000, 5001, 8404

### 2. Пользователи базы данных
По умолчанию создаются следующие пользователи:
- `autobase_user`: для приложения
- `replicator`: для репликации
- `postgres`: суперпользователь

### 3. Изменение паролей
Пароли хранятся в `ansible/inventories/production/hosts.yml` и должны быть изменены перед продакшн развертыванием.

## Резервное копирование

### 1. PostgreSQL бэкапы
```bash
# Создание бэкапа через HAProxy
pg_dump -h 77.105.182.79 -p 5000 -U autobase_user autobase > backup_$(date +%Y%m%d_%H%M%S).sql

# Восстановление
psql -h 77.105.182.79 -p 5000 -U autobase_user autobase < backup_file.sql
```

### 2. ETCD бэкапы
```bash
# Создание снепшота
etcdctl snapshot save snapshot_$(date +%Y%m%d_%H%M%S).db --endpoints=77.105.182.79:34025
```

## Поиск и устранение проблем

### 1. Проблемы с подключением
```bash
# Проверьте HAProxy
curl http://77.105.182.79:8404/stats

# Проверьте Patroni
curl http://77.105.182.79:34023/health

# Проверьте ETCD
etcdctl endpoint health --endpoints=77.105.182.79:34025
```

### 2. Проблемы с репликацией
```bash
# Проверьте статус репликации в PostgreSQL
psql -h 77.105.182.79 -p 5000 -U autobase_user -d autobase -c "SELECT * FROM pg_stat_replication;"
```

### 3. Проблемы с Patroni
```bash
# Проверьте конфигурацию кластера
curl http://77.105.182.79:34023/cluster

# Принудительная смена мастера
curl -X POST http://77.105.182.79:34024/failover
```

## Полезные команды

### Ansible команды
```bash
# Проверить все хосты
ansible all -i ansible/inventories/production/hosts.yml -m ping

# Обновить систему на всех серверах
ansible all -i ansible/inventories/production/hosts.yml -m apt -a "update_cache=yes upgrade=yes"

# Проверить статус сервисов
ansible all -i ansible/inventories/production/hosts.yml -m shell -a "systemctl status"
```

### Мониторинг ресурсов
```bash
# Проверить загрузку CPU
ansible all -i ansible/inventories/production/hosts.yml -m shell -a "top -bn1 | grep 'Cpu(s)'"

# Проверить использование памяти
ansible all -i ansible/inventories/production/hosts.yml -m shell -a "free -h"

# Проверить дисковое пространство
ansible all -i ansible/inventories/production/hosts.yml -m shell -a "df -h"
```

## Контакты и поддержка

Если возникли проблемы:
1. Проверьте логи соответствующих сервисов
2. Используйте команды из раздела "Поиск и устранение проблем"
3. Создайте issue в репозитории проекта

## Следующие шаги

После успешного развертывания:
1. Настройте мониторинг и алерты
2. Настройте регулярные бэкапы
3. Обновите пароли по умолчанию
4. Настройте логирование и ротацию логов
5. Протестируйте отказоустойчивость системы