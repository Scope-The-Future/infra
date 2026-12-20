# infra
Docker Compose и инфраструктура проекта, k8s, автодеплой

## Внешние порты

| Сервис | Внешний порт |
|---|---|
| nginx (единственная точка входа) | 80 |
| order-service | 8001 |
| restaurant-menu-service | 8002 |
| booking-service| 8003 |
| identity-service | 8004 |
| reference-books-nomenclature-service | 8005 |
| gateway-ws | 8006 |

Подключение identity-service к существующим PostgreSQL/Redis/RabbitMQ и порядок
миграций: [global-server/identity/README.md](global-server/identity/README.md).

Порты сервисов оставлены для отладки. Штатный путь — через nginx.

## nginx (global-server)

`global-server/nginx/conf.d/default.conf` проксирует запросы по именам хостов:

| Host | Куда | Что доступно |
|---|---|---|
| `gateway.localhost` и любой неизвестный Host (точки по IP/VPN) | `gateway-ws:8080` | `/ws/v1`, `/healthz` |
| `api.localhost` | `order-service:8000` | всё |
| `menu.localhost` | `restaurant-menu-service:8000` | всё |
| `booking.localhost` | `booking-service:8000` | всё |
| `identity.localhost` | `identity-service:8000` | всё |
| `storage.localhost` | `minio:9000` | S3 API для presigned GET картинок меню |

`/internal/*` у gateway-ws, order-service, restaurant-menu-service и
booking-service наружу не отдаётся (404); эти эндпоинты доступны только внутри
compose-сети.

Для локальной разработки добавьте имена в `C:\Windows\System32\drivers\etc\hosts`
(или `/etc/hosts`):

```text
127.0.0.1 gateway.localhost api.localhost menu.localhost booking.localhost identity.localhost storage.localhost
```

Проверка и перезагрузка конфига:

```bash
cd infra/global-server
docker compose up -d nginx
docker compose exec nginx nginx -t
docker compose exec nginx nginx -s reload

curl http://gateway.localhost/healthz
curl http://api.localhost/docs
```

Фиксированная подсеть `172.31.250.0/24` нужна cloud-platform: gateway-ws должен
доверять `X-Forwarded-For` только от nginx и запускается с
`--proxy-headers --forwarded-allow-ips=172.31.250.0/24`. Без этого проверка
VPN-IP точки увидит адрес nginx вместо адреса клиента.

## Синхронизация booking-service с точками

`booking-service` подключён к `gateway-ws` и RabbitMQ в `global-server/docker-compose.yml`:

- `GATEWAY_URL=http://gateway-ws:8080` и `INTERNAL_TOKEN` (= `GATEWAY_INTERNAL_TOKEN`)
  — сервис вызывает `/internal/v1/points/{point_id}/reservations` шлюза, чтобы
  отправить бронь в точку и отменить её; для этого в `depends_on` добавлен
  `gateway-ws`;
- `RABBITMQ_URL` и `POINT_EVENTS_CONSUMER` (`BOOKING_POINT_EVENTS_CONSUMER`,
  по умолчанию `1`) — очередь `booking-service.point-events` читает
  `point.reservation.*` из `platform.events`, которые публикует `gateway-ws`;
  без `RABBITMQ_URL` consumer выключен и сервис работает только по HTTP.

## Хранилище и базы данных

- `minio` — S3-совместимое хранилище картинок меню. Бакет `${MINIO_BUCKET}`
  (по умолчанию `menu-assets`) создаётся автоматически при первом старте.
  Официальные образы `minio/minio` больше не публикуются публично, поэтому
  используется `bitnamilegacy/minio`. Presigned GET подписывается публичным
  эндпоинтом `MINIO_PUBLIC_ENDPOINT` (`http://storage.localhost`), поэтому
  `storage.localhost` должен резолвиться у клиента и проходить через nginx.
- Каждый сервис со своими миграциями получает отдельную БД (создаётся скриптом
  `global-server/postgres/init/01-create-databases.sh` при первой инициализации
  тома `pgdata`): `fleet_sync` — gateway-ws, `restaurant_order` — order-service,
  `restaurant_menu` — restaurant-menu-service, `restaurant_booking` —
  booking-service. Это исключает конфликт `alembic_version`. Если том `pgdata`
  уже существует, создайте БД вручную:
  `CREATE DATABASE fleet_sync; CREATE DATABASE restaurant_order; CREATE DATABASE restaurant_menu; CREATE DATABASE restaurant_booking;`.

## Локальное приложение

`local-app/docker-compose.yml` поднимает точку отдельно: PostgreSQL на 5433,
Redis на 6380, .NET server на 8080.
