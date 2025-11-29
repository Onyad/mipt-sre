# Структура переменных Ansible

## Обзор

Переменные организованы по иерархическому принципу с использованием `group_vars` для лучшего управления и переиспользования.

## Файлы переменных

### `group_vars/all.yml`
Глобальные переменные, доступные всем хостам:

```yaml
# Основные настройки
cluster_name: "postgresql-cluster"
etcd_version: "3.5.9"
postgresql_version: "15"
patroni_version: "3.0.4"

# Сетевые порты
etcd_peer_port: 2380
etcd_client_port: 2379
postgresql_port: 5432

# Базовые директории
base_data_dir: "/var/lib"
base_log_dir: "/var/log"

# Безопасность
cluster_token: "postgresql-ha-cluster-token"

# SSH настройки
ansible_ssh_private_key_file: "~/.ssh/id_rsa"
ansible_python_interpreter: "/usr/bin/python3"
```

### `group_vars/etcd.yml`
Переменные для ETCD нод:

```yaml
# ETCD специфичные настройки
etcd_data_dir: "{{ base_data_dir }}/etcd"
etcd_cluster_token: "{{ cluster_token }}"
etcd_internal_ip: "{{ ansible_host }}"
```

### `group_vars/postgres.yml`
Переменные для PostgreSQL + Patroni нод:

```yaml
# Директории для PostgreSQL
patroni_data_dir: "{{ base_data_dir }}/postgresql/{{ postgresql_version }}/main"
patroni_log_dir: "{{ base_log_dir }}/patroni"

# Внутренние IP адреса
patroni_internal_ip: "{{ ansible_host }}"

# Patroni настройки
patroni_restapi_port: 8008
```

### `group_vars/haproxy.yml`
Переменные для HAProxy:

```yaml
# Порты для HAProxy
haproxy_stats_port: 8404
haproxy_pg_master_port: 5000
haproxy_pg_replica_port: 5001

# Настройки статистики
haproxy_stats_uri: "/stats"
```

## Переменные в inventory

### `inventories/production/hosts.yml`
Переменные хостов (только те, которые уникальны для хостов):

```yaml
all:
  children:
    etcd:
      hosts:
        etcd-1:
          ansible_host: 127.0.0.1
          ansible_port: 34022
          etcd_node_id: 1
        etcd-2:
          ansible_host: 127.0.0.1
          ansible_port: 34023
          etcd_node_id: 2
        etcd-3:
          ansible_host: 127.0.0.1
          ansible_port: 34024
          etcd_node_id: 3
    
    postgres:
      hosts:
        postgres-1:
          ansible_host: 127.0.0.1
          ansible_port: 34025
          patroni_node_id: 1
          patroni_role: master
        postgres-2:
          ansible_host: 127.0.0.1
          ansible_port: 34026
          patroni_node_id: 2
          patroni_role: replica
        postgres-3:
          ansible_host: 127.0.0.1
          ansible_port: 34027
          patroni_node_id: 3
          patroni_role: replica
    
    haproxy:
      hosts:
        haproxy-1:
          ansible_host: 127.0.0.1
          ansible_port: 34028

  vars:
    ansible_user: ubuntu
```

## Использование переменных в шаблонах

### ETCD шаблоны
- `etcd.conf.j2`: использует `cluster_name`, `etcd_node_id`, `etcd_data_dir`, `etcd_internal_ip`, `etcd_peer_port`, `etcd_client_port`, `etcd_cluster_token`
- `etcd.service.j2`: использует `etcd_data_dir`
- `etcd.env.j2`: использует все ETCD переменные

### PostgreSQL/Patroni шаблоны
- `patroni.yml.j2`: использует `cluster_name`, `patroni_internal_ip`, `postgresql_version`, `patroni_data_dir`, `patroni_log_dir`, `postgresql_port`
- `patroni.service.j2`: использует `patroni_data_dir`, `patroni_log_dir`
- `patroni.env.j2`: использует `patroni_node_id`, `patroni_data_dir`, `patroni_log_dir`, `postgresql_version`

### HAProxy шаблоны
- `haproxy.cfg.j2`: использует `haproxy_stats_port`, `haproxy_pg_master_port`, `haproxy_pg_replica_port`, `haproxy_stats_uri`

## Принципы организации

1. **Централизация**: Общие переменные в `group_vars/all.yml`
2. **Специализация**: Групповые переменные в соответствующих `group_vars/*.yml`
3. **Уникальность**: Только уникальные для хостов переменные в inventory
4. **Наследование**: Использование переменных через `{{ variable_name }}`
5. **Минимализм**: Только действительно необходимые переменные

## Преимущества такой структуры

- **Легкость поддержки**: Все переменные сгруппированы по назначению
- **Переиспользование**: Общие переменные доступны всем группам
- **Масштабируемость**: Легко добавлять новые хосты и группы
- **Читаемость**: Понятная структура и имена переменных
- **Безопасность**: Сensitive данные можно вынести в зашифрованные файлы

## Иерархия переменных

1. `group_vars/all.yml` (самый низкий приоритет)
2. `group_vars/{group}.yml`
3. `host_vars/{host}.yml` (если есть)
4. Inventory хост переменные (самый высокий приоритет)

Это позволяет переопределять переменные на более высоких уровнях при необходимости.