# Identity в общей инфраструктуре

Один контейнер identity-service при запуске выполняет миграции Alembic, создание начального администратора и запуск API. PostgreSQL, Redis и RabbitMQ используются из общей инфраструктуры. Данные не удаляются при повторном запуске.

Роль `identity_app` создаётся автоматически; пользователь миграционного DSN должен иметь право CREATEROLE. В Docker secrets передаются `IDENTITY_MIGRATION_DATABASE_URL_FILE` с DSN владельца БД, `IDENTITY_RUNTIME_PASSWORD_FILE`, `IDENTITY_ADMIN_PASSWORD_FILE` и `IDENTITY_KEY_ENCRYPTION_KEY_FILE`. Задайте также `IDENTITY_ADMIN_LOGIN`, JWT и параметры RabbitMQ в окружении Compose. Миграционный DSN доступен внутри контейнера: ограничьте доступ к контейнеру и секретам.

```sh
docker compose build identity-service
docker compose up -d identity-service
```

Миграции и bootstrap защищены блокировками PostgreSQL. Если любой шаг завершается ошибкой, API не запускается. Подробнее см. README identity-service.
