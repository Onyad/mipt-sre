```
# Синхронизация секретов в k8s
scripts/sync-secret-k8s.sh

# Задеплоить все что связано с ansible
scripts/deploy-infrastructure-simple.sh

# Задеплоить миграцию, надо запустить всего один раз
scripts/run-postgres-migration.sh

# Сгенерировать values для helm из common config
scripts/generate-helm-values.sh

# Развернуть подики с приложениями
scripts/deploy-application-simple.sh
```