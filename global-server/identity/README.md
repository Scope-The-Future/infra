# Identity в общей инфраструктуре

Скопируйте `.env.example` в `.env` и заполните `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`, `IDENTITY_RUNTIME_PASSWORD`, `IDENTITY_ADMIN_LOGIN`, `IDENTITY_ADMIN_PASSWORD` и `KEY_ENCRYPTION_KEY`. Администратор PostgreSQL должен иметь право CREATEROLE. Файлы секретов для identity не требуются.

Ключ Fernet сгенерируйте один раз командой `docker compose run --rm --no-deps --entrypoint python identity-service -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"` после сборки образа; сохраните его в `.env` и при последующих запусках не меняйте. Пароль администратора — не менее 16 символов. Не добавляйте заполненный `.env` в Git.

```sh
docker compose build identity-service
docker compose up -d identity-service
```

Один контейнер запускает миграции, создаёт роль БД и администратора и запускает API. PostgreSQL, Redis и RabbitMQ остаются отдельными общими сервисами. При ошибке инициализации API не запускается; повторный запуск сохраняет данные.
