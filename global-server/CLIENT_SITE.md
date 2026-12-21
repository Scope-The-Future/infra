# Подключение сайта

Рядом расположить `infra`, `cloud-platform` и `client-site`. Использовать ветки
`feature/client-site-compose` в infra, `feature/site-socket-integration` в cloud-platform и
`feature/connect-cloud-api` в client-site. Cloud-ветка основана на
`test/socket-tests`, infra-ветка — на `tests/socket-tests`.

В `.env` задать `CLIENT_SITE_POINT_ID` — UUID точки, которая уже отправила меню,
а также общие JWT_ISSUER/JWT_AUDIENCE и секреты согласно `.env.example` и
`identity/README.md`. Нужна заранее созданная роль identity_app и отдельный
активный клиент с назначением customer. Bootstrap создаёт администратора, но не
клиентский аккаунт. Регистрация клиентов и обновление токенов ещё не реализованы.

После запуска сайта через Compose: `http://site.localhost/`; nginx направляет
`/api/site/*` в FastAPI сайта. Тот обращается к menu, order и identity; внутренний
токен не передаётся в браузер. Сервис заказов проверяет подпись токена через
JWKS identity, audience и issuer. Выход удаляет токен в браузере; order-service
не проверяет отзыв сессии онлайн, поэтому выданный JWT остаётся действителен до
истечения (10 минут). Чтобы ограничить этот риск, требуется отдельная доработка
проверки сессий.

Пример nginx-конфигурации использует HTTP и предназначен для локальной разработки.
Для настоящих пользователей необходим HTTPS. Оплата требует отдельного платёжного
сервиса; создание заказа не означает оплату или передачу его на кухню.
