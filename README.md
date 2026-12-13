# infra
Docker Compose и инфраструктура проекта, k8s, автодеплой
| Сервис | Внешний порт |
|---|---|
| order-service | 8001 |
| restaurant-menu-service | 8002 |
| booking-service| 8003 |
| identity-service | 8004 |
| reference-books-nomenclature-service | 8005 |
| gateway-ws | 8006 |

Подключение identity-service к существующим PostgreSQL/Redis/RabbitMQ и порядок
миграций: [global-server/identity/README.md](global-server/identity/README.md).
