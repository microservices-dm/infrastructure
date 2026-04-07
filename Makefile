.PHONY: help build up down restart logs shell composer jwt-keys migrate

help: ## Показать помощь
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'

build: ## Собрать все контейнеры
	docker-compose build

up: ## Запустить все сервисы
	docker-compose up -d

down: ## Остановить все сервисы
	docker-compose down

restart: down up ## Перезапустить все сервисы

logs: ## Показать логи всех сервисов
	docker-compose logs -f

logs-gateway: ## Логи Gateway
	docker-compose logs -f gateway gateway_nginx

logs-user: ## Логи User Service
	docker-compose logs -f user_service user_service_nginx

logs-product: ## Логи Product Service
	docker-compose logs -f product_service product_service_nginx

ps: ## Показать статус контейнеров
	docker-compose ps

# === Shell команды ===

shell-gateway: ## Войти в контейнер Gateway
	docker-compose exec gateway /bin/bash

shell-user: ## Войти в контейнер User Service
	docker-compose exec user_service /bin/bash

shell-product: ## Войти в контейнер Product Service
	docker-compose exec product_service /bin/bash

shell-order: ## Войти в контейнер Order Service
	docker-compose exec order_service /bin/bash

# === Composer команды ===

composer-install-gateway: ## Установить зависимости Gateway
	docker-compose exec gateway composer install

composer-install-user: ## Установить зависимости User Service
	docker-compose exec user_service composer install

composer-install-product: ## Установить зависимости Product Service
	docker-compose exec product_service composer install

composer-install-all: composer-install-gateway composer-install-user composer-install-product ## Установить все зависимости

composer-update-gateway: ## Обновить зависимости Gateway
	docker-compose exec gateway composer update

# === JWT ключи ===

jwt-keys-user: ## Генерация JWT ключей для User Service
	docker-compose exec user_service mkdir -p config/jwt
	docker-compose exec user_service openssl genpkey -algorithm RSA -out config/jwt/private.pem -pkeyopt rsa_keygen_bits:4096
	docker-compose exec user_service openssl rsa -pubout -in config/jwt/private.pem -out config/jwt/public.pem
	docker-compose exec user_service chmod 644 config/jwt/private.pem
	docker-compose exec user_service chmod 644 config/jwt/public.pem
	@echo "JWT ключи созданы в services/user-service/config/jwt/"
	@echo "Скопируйте public.pem в gateway/config/jwt/ для валидации токенов"

copy-jwt-public-key: ## Копировать public key в Gateway
	mkdir -p gateway/config/jwt
	cp services/user-service/config/jwt/public.pem gateway/config/jwt/public.pem
	@echo "Public key скопирован в Gateway"

# === Миграции ===

migration-create-user: ## Создать миграцию для User Service
	docker-compose exec user_service php bin/console make:migration

migration-migrate-user: ## Применить миграции User Service
	docker-compose exec user_service php bin/console doctrine:migrations:migrate --no-interaction

migration-migrate-product: ## Применить миграции Product Service
	docker-compose exec product_service php bin/console doctrine:migrations:migrate --no-interaction

migration-migrate-order: ## Применить миграции Order Service
	docker-compose exec order_service php bin/console doctrine:migrations:migrate --no-interaction

migration-migrate-all: migration-migrate-user migration-migrate-product migration-migrate-order ## Применить все миграции

# === База данных ===

db-create-user: ## Создать БД User Service
	docker-compose exec user_service php bin/console doctrine:database:create --if-not-exists

db-schema-update-user: ## Обновить схему БД User Service
	docker-compose exec user_service php bin/console doctrine:schema:update --force

db-fixtures-user: ## Загрузить фикстуры User Service (если используете)
	docker-compose exec user_service php bin/console doctrine:fixtures:load --no-interaction

# === Symfony команды ===

cache-clear-gateway: ## Очистить кэш Gateway
	docker-compose exec gateway php bin/console cache:clear

cache-clear-user: ## Очистить кэш User Service
	docker-compose exec user_service php bin/console cache:clear

cache-clear-all: ## Очистить кэш всех сервисов
	docker-compose exec gateway php bin/console cache:clear
	docker-compose exec user_service php bin/console cache:clear
	docker-compose exec product_service php bin/console cache:clear
	docker-compose exec order_service php bin/console cache:clear

# === Messenger (RabbitMQ) ===

messenger-consume-user: ## Запустить consumer для User Service
	docker-compose exec user_service php bin/console messenger:consume async -vv

messenger-consume-product: ## Запустить consumer для Product Service
	docker-compose exec product_service php bin/console messenger:consume async -vv

messenger-failed-retry: ## Повторить failed сообщения
	docker-compose exec user_service php bin/console messenger:failed:retry -vv

# === Elasticsearch ===

elasticsearch-reindex: ## Переиндексировать все продукты
	docker-compose exec product_service php bin/console app:reindex-products

# === Полная установка ===

install: build up jwt-keys-user copy-jwt-public-key composer-install-all migration-migrate-all ## Полная установка проекта
	@echo "================================"
	@echo "Установка завершена!"
	@echo "================================"
	@echo "Gateway:          http://localhost:8080"
	@echo "User Service:     http://localhost:8081"
	@echo "Product Service:  http://localhost:8082"
	@echo "Order Service:    http://localhost:8083"
	@echo "RabbitMQ:         http://localhost:15672 (guest/guest)"
	@echo "Adminer:          http://localhost:8090"
	@echo "Elasticsearch:    http://localhost:9200"
	@echo "================================"

# === Тестирование ===

test-user: ## Запустить тесты User Service
	docker-compose exec user_service php bin/phpunit

test-product: ## Запустить тесты Product Service
	docker-compose exec product_service php bin/phpunit

# === Очистка ===

clean: down ## Полная очистка (удалить контейнеры и volumes)
	docker-compose down -v
	@echo "Все контейнеры и volumes удалены"

prune: ## Очистить неиспользуемые Docker ресурсы
	docker system prune -af
	docker volume prune -f