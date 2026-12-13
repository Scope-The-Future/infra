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

`/internal/*` у gateway-ws наружу не отдаётся (404).

Для локальной разработки добавьте имена в `C:\Windows\System32\drivers\etc\hosts`
(или `/etc/hosts`):

```text
127.0.0.1 gateway.localhost api.localhost menu.localhost booking.localhost identity.localhost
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

## Локальное приложение

`local-app/docker-compose.yml` поднимает точку отдельно: PostgreSQL на 5433,
Redis на 6380, .NET server на 8080.
