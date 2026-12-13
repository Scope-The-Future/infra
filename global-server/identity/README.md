# Подключение identity-service к общей infra

Используются уже объявленные в `global-server/docker-compose.yml` сервисы:
`postgres:5432`, `redis:6379`, `rabbitmq:5672`. Новых БД, Redis-инстансов,
RabbitMQ-инстансов и persistent volumes для identity не добавляется.

Приложение хранит таблицы в схеме identity существующей POSTGRES_DB. Alembic использует
таблицу `public.identity_alembic_version`, чтобы не конфликтовать с другими сервисами.
Роль identity_app должна быть создана заранее администратором существующего Postgres.
Задания Compose не создают роли и не меняют их пароли. Секрет runtime должен
соответствовать паролю identity_app; управление ролью и её паролем выполняется отдельно.

## Подготовка окружения

Репозитории должны лежать рядом: `infra/` и `cloud-platform/`; относительные build-пути
сохранены. Обе ветки `refactor/identity-existing-infra` основаны на develop.

Сохранить действующие POSTGRES_DB/USER/PASSWORD и RABBITMQ_USER/PASSWORD/VHOST.
Не менять их и не переинициализировать volumes существующего стека. Добавить настройки
identity из `.env.example` в действующее окружение Compose. Шаблон приведён к UTF-8.
POSTGRES_PASSWORD и RABBITMQ_PASSWORD по существующему контракту поступают через
окружение Compose; их значения также должен выдавать secrets manager.

Secrets manager должен подготовить на Docker-хосте три файла:

| Переменная пути | Содержимое файла |
| --- | --- |
| IDENTITY_RUNTIME_PASSWORD_FILE | Пароль роли identity_app |
| IDENTITY_KEY_ENCRYPTION_KEY_FILE | Fernet-ключ, постоянный и общий для всех реплик |
| IDENTITY_ADMIN_PASSWORD_FILE | Пароль первоначального администратора, минимум 16 символов |

Compose монтирует их как secrets. Содержимое не хранится в Git. Compose сам по себе
не является secrets manager. Настроить реальные JWT_ISSUER/JWT_AUDIENCE;
KEY_ENCRYPTION_ID должен соответствовать версии Fernet-ключа.

## Порядок запуска

1. `identity-migrate` ждёт готовности существующего postgres, выполняет
   `alembic upgrade head`: Python-ревизии создают таблицы, каталог и выдают права
   на схему identity заранее созданной роли identity_app. Отдельных SQL-скриптов нет.
2. `identity-bootstrap` запускается только после успешных миграций и создаёт администратора.
3. `identity-service` запускается после bootstrap и готовности postgres, redis, rabbitmq.

Мигратор и bootstrap используют POSTGRES_USER владельца из текущей infra. Runtime
получает только пароль identity_app; весь общий env_file ему больше не передаётся.
Мигратор должен иметь права создания схемы и выдачи прав на её объекты в существующей БД.
Право CREATEROLE ему не требуется.
Порт identity-service остаётся 8004:8000. Другие сервисы и их подключения не меняются.

Для следующего релиза собрать targets runtime/setup, затем явно повторить задания:

```sh
docker compose build identity-migrate identity-bootstrap identity-service
docker compose run --rm identity-migrate
docker compose run --rm identity-bootstrap
docker compose up -d identity-service
```

Старый завершённый one-shot контейнер не заменяет миграции нового релиза.
Bootstrap идемпотентен, не сбрасывает пароль и не обходит MFA. До реализации регистрации
MFA и входа не выдавать административные сессии обходным способом.

Кеш в общем Redis: jwks:{<issuer>} и jwks-version:{<issuer>}, TTL 60 секунд.
RabbitMQ использует существующего пользователя и vhost. Потребители должны иметь
durable очереди с binding на exchange identity, routing key identity.key.rotated.
Неразмаршрутизированные события повторяются и после 10 попыток уходят в dead letter;
мониторить соответствующие ERROR-логи и outbox.dead_lettered_at.

Для внешнего PostgreSQL вместо внутреннего host-контракта можно передать DATABASE_URL
или DATABASE_URL_FILE с sslmode=verify-full и смонтированными CA/client-сертификатами.
