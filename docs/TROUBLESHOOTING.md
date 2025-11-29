# 🔧 Troubleshooting Guide

## 🚨 Частые проблемы и решения

### 1. SSH Host Key Verification Failed

**Проблема:**
```
[ERROR]: Task failed: Failed to connect to the host via ssh: Host key verification failed.
fatal: [etcd-1]: UNREACHABLE!
```

**Причина:** Ansible проверяет SSH ключи хостов при первом подключении.

**Решение:** ✅ **Уже исправлено!**
Добавил в [`ansible/inventories/production/hosts.yml`](mfti-autobase/ansible/inventories/production/hosts.yml):
```yaml
vars:
  ansible_ssh_common_args: '-o StrictHostKeyChecking=no'
```

**Если проблема осталась:**
```bash
# Вручную добавить ключи хостов
ssh-keyscan -p 34025 77.105.182.79 >> ~/.ssh/known_hosts
ssh-keyscan -p 34026 77.105.182.79 >> ~/.ssh/known_hosts
ssh-keyscan -p 34027 77.105.182.79 >> ~/.ssh/known_hosts
ssh-keyscan -p 34023 77.105.182.79 >> ~/.ssh/known_hosts
ssh-keyscan -p 34024 77.105.182.79 >> ~/.ssh/known_hosts
ssh-keyscan -p 34022 77.105.182.79 >> ~/.ssh/known_hosts
```

---

### 2. YAML Parsing Error

**Проблема:**
```
[ERROR]: YAML parsing failed: Colons in unquoted values must be followed by a non-space character.
Origin: /path/to/playbook.yml:71:9
```

**Причина:** Неправильная структура YAML - отсутствует обертка playbook.

**Решение:** ✅ **Уже исправлено!**
Основная проблема была в том, что файлы были неправильного типа.

**Правильная архитектура:**
- **Основной playbook:** [`deploy-all.yml`](mfti-autobase/ansible/playbooks/deploy-all.yml) - содержит `hosts`, `vars`, `handlers`
- **Task files:** [`etcd.yml`](mfti-autobase/ansible/playbooks/etcd.yml), [`postgresql.yml`](mfti-autobase/ansible/playbooks/postgresql.yml), [`haproxy.yml`](mfti-autobase/ansible/playbooks/haproxy.yml) - содержат только задачи

**Было (неправильно):**
```yaml
# etcd.yml - полноценный playbook (ошибка!)
---
- name: Setup ETCD Cluster
  hosts: etcd
  become: yes
  vars:
    etcd_version: "3.5.9"
  tasks:
    - name: Create etcd user
      user:
        name: etcd
```

**Стало (правильно):**
```yaml
# deploy-all.yml - основной playbook
---
- name: Deploy PostgreSQL HA Cluster
  hosts: etcd,postgres,haproxy
  become: yes
  vars:
    etcd_version: "3.5.9"
    etcd_cluster_name: "postgresql-cluster"
    # ... все переменные здесь
  
  tasks:
    - name: Include ETCD deployment
      include_tasks: etcd.yml
      when: inventory_hostname in groups['etcd']
    # ... остальные include_tasks

  handlers:
    # ... все handlers здесь
```

```yaml
# etcd.yml - task file (только задачи)
---
- name: Create etcd user
  user:
    name: etcd
    system: yes
    shell: /bin/false
    home: "{{ etcd_data_dir }}"
# ... остальные задачи без hosts/vars/handlers
```

---

### 2.1. Include Tasks vs Playbook Structure

**Проблема:** `[ERROR]: conflicting action statements: hosts, tasks`

**Причина:** Файлы были playbook вместо task files для `include_tasks`.

**Решение:** ✅ **Уже исправлено!**
- Переформатировал все файлы в task files (без `hosts`, `vars`, `handlers`)
- Перенес все переменные и handlers в основной playbook `deploy-all.yml`
- Использую `include_tasks` для модульной структуры

**Преимущества нового подхода:**
- ✅ Четкое разделение ответственности
- ✅ Легче тестировать отдельные компоненты
- ✅ Переменные централизованы в одном месте
- ✅ Handlers доступны для всех task files

---

### 3. Permission Denied (SSH)

**Проблема:**
```
Permission denied (publickey,password).
fatal: [etcd-1]: UNREACHABLE!
```

**Решение:**
```bash
# 1. Проверить SSH ключ
ssh-add -l

# 2. Добавить SSH ключ если нужно
ssh-add ~/.ssh/id_rsa

# 3. Проверить подключение вручную
ssh -p 34025 Onyad@77.105.182.79

# 4. Если не работает, проверить права на файл ключа
chmod 600 ~/.ssh/id_rsa
chmod 644 ~/.ssh/id_rsa.pub
```

---

### 4. Python Interpreter Issues

**Проблема:**
```
[WARNING]: Host 'postgres-1' is using the discovered Python interpreter at '/usr/bin/python3.12'
```

**Решение:** ✅ **Уже исправлено!**
Добавил в inventory:
```yaml
vars:
  ansible_python_interpreter: /usr/bin/python3
```

---

### 5. Kubernetes Permission Issues

**Проблема:**
```
Error from server (Forbidden): nodes is forbidden
Error from server (Forbidden): cluster-info is forbidden
```

**Решение:** ✅ **Уже исправлено!**
Используйте simple версии скриптов:
```bash
# Эти скрипты не используют кластерные команды
./scripts/deploy-all-simple.sh
./scripts/deploy-api-simple.sh
./scripts/deploy-infrastructure-simple.sh
```

---

## 🔍 Диагностика проблем

### Проверка SSH подключения:
```bash
# Проверить все хосты
ansible -i ansible/inventories/production/hosts.yml all -m ping

# Проверить конкретную группу
ansible -i ansible/inventories/production/hosts.yml etcd -m ping
ansible -i ansible/inventories/production/hosts.yml postgres -m ping
ansible -i ansible/inventories/production/hosts.yml haproxy -m ping
```

### Проверка Ansible синтаксиса:
```bash
# Проверить синтаксис всех playbook
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/etcd.yml --syntax-check
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/postgresql.yml --syntax-check
ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/haproxy.yml --syntax-check
```

### Проверка Kubernetes доступа:
```bash
# Проверить доступ к namespace (должно работать)
kubectl get namespace sre-cource-student-14
kubectl get pods -n sre-cource-student-14

# Проверить кластерные команды (не должны работать - это нормально)
kubectl get nodes  # Forbidden - OK
kubectl cluster-info  # Forbidden - OK
```

---

## 🚀 Быстрый старт после исправлений

### 1. Полное развертывание:
```bash
./scripts/deploy-all-simple.sh
```

### 2. По шагам:
```bash
# Шаг 1: Инфраструктура
./scripts/deploy-infrastructure-simple.sh

# Шаг 2: API
./scripts/deploy-api-simple.sh
```

### 3. Проверка результата:
```bash
# Проверить поды API
kubectl get pods -n sre-cource-student-14

# Проверить сервисы
kubectl get svc -n sre-cource-student-14

# Проверить ingress
kubectl get ingress -n sre-cource-student-14
```

---

## 📋 Список исправленных проблем

- ✅ **SSH Host Key Verification** - добавлен `StrictHostKeyChecking=no`
- ✅ **YAML Structure** - исправлены все playbook файлы
- ✅ **Python Interpreter** - явно указан путь к Python
- ✅ **Kubernetes Permissions** - созданы simple версии скриптов
- ✅ **Missing application simple script** - создан `deploy-application-simple.sh`

---

## 🎯 Если проблемы остались

1. **Проверьте логи:**
   ```bash
   # Ansible verbose output
   ansible-playbook -i ansible/inventories/production/hosts.yml ansible/playbooks/deploy-all.yml -vvv
   
   # Kubernetes logs
   kubectl logs -n sre-cource-student-14 deployment/autobase-api
   ```

2. **Проверьте переменные:**
   ```bash
   # Показать все переменные для хоста
   ansible -i ansible/inventories/production/hosts.yml etcd-1 -m setup
   ```

3. **Проверьте сетевое подключение:**
   ```bash
   # Telnet к портам
   telnet 77.105.182.79 34025  # ETCD-1
   telnet 77.105.182.79 34023  # PostgreSQL-1
   telnet 77.105.182.79 34022  # HAProxy
   ```

Все основные проблемы исправлены! 🚀