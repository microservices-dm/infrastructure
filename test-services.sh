#!/bin/bash
# test-services.sh - Скрипт для тестирования микросервисов

echo "==================================="
echo "Testing Microservices"
echo "==================================="

# Цвета для вывода
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Функция для проверки
check_service() {
    local service_name=$1
    local url=$2

    echo -n "Checking $service_name... "

    if curl -s -f "$url" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ OK${NC}"
        return 0
    else
        response=$(curl -s -o /dev/null -w "%{http_code}" "$url")
        if [ "$response" = "000" ]; then
            echo -e "${RED}✗ Connection refused${NC}"
        else
            echo -e "${YELLOW}⚠ HTTP $response${NC}"
        fi
        return 1
    fi
}

# 1. Проверка Docker контейнеров
echo -e "\n${YELLOW}1. Docker Containers Status:${NC}"
docker-compose ps

# 2. Проверка PHP-FPM
echo -e "\n${YELLOW}2. Checking PHP-FPM:${NC}"
docker-compose exec -T gateway php -v > /dev/null 2>&1 && echo -e "${GREEN}✓ Gateway PHP-FPM${NC}" || echo -e "${RED}✗ Gateway PHP-FPM${NC}"
docker-compose exec -T user_service php -v > /dev/null 2>&1 && echo -e "${GREEN}✓ User Service PHP-FPM${NC}" || echo -e "${RED}✗ User Service PHP-FPM${NC}"

# 3. Проверка Nginx конфигов
echo -e "\n${YELLOW}3. Checking Nginx Configs:${NC}"
docker-compose exec -T gateway_nginx nginx -t 2>&1 | grep -q "successful" && echo -e "${GREEN}✓ Gateway Nginx${NC}" || echo -e "${RED}✗ Gateway Nginx${NC}"
docker-compose exec -T user_service_nginx nginx -t 2>&1 | grep -q "successful" && echo -e "${GREEN}✓ User Service Nginx${NC}" || echo -e "${RED}✗ User Service Nginx${NC}"

# 4. Проверка Symfony
echo -e "\n${YELLOW}4. Checking Symfony:${NC}"
docker-compose exec -T gateway php bin/console about > /dev/null 2>&1 && echo -e "${GREEN}✓ Gateway Symfony${NC}" || echo -e "${RED}✗ Gateway Symfony${NC}"
docker-compose exec -T user_service php bin/console about > /dev/null 2>&1 && echo -e "${GREEN}✓ User Service Symfony${NC}" || echo -e "${RED}✗ User Service Symfony${NC}"

# 5. Проверка БД
echo -e "\n${YELLOW}5. Checking Databases:${NC}"
docker-compose exec -T user_db pg_isready -U user > /dev/null 2>&1 && echo -e "${GREEN}✓ User DB${NC}" || echo -e "${RED}✗ User DB${NC}"

# 6. Проверка роутов
echo -e "\n${YELLOW}6. Checking Routes:${NC}"
echo "User Service routes:"
docker-compose exec -T user_service php bin/console debug:router | grep -i auth || echo "No auth routes found!"

# 7. HTTP тесты
echo -e "\n${YELLOW}7. HTTP Tests:${NC}"
check_service "Gateway (direct)" "http://localhost:8080"
check_service "User Service (direct)" "http://localhost:8081"

# 8. Тест регистрации
echo -e "\n${YELLOW}8. Testing Registration:${NC}"
echo "Trying to register user via User Service..."
response=$(curl -s -w "\n%{http_code}" -X POST http://localhost:8081/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"password123","name":"Test User"}' 2>&1)

http_code=$(echo "$response" | tail -n 1)
body=$(echo "$response" | head -n -1)

echo "HTTP Code: $http_code"
echo "Response: $body"

if [ "$http_code" = "200" ] || [ "$http_code" = "201" ]; then
    echo -e "${GREEN}✓ Registration works!${NC}"
elif [ "$http_code" = "404" ]; then
    echo -e "${RED}✗ 404 - Route not found or controller missing${NC}"
elif [ "$http_code" = "500" ]; then
    echo -e "${RED}✗ 500 - Server error${NC}"
else
    echo -e "${YELLOW}⚠ Unexpected response${NC}"
fi

# 9. Логи
echo -e "\n${YELLOW}9. Recent Logs:${NC}"
echo "User Service Nginx logs (last 5 lines):"
docker-compose logs --tail=5 user_service_nginx

echo -e "\nUser Service PHP logs (last 5 lines):"
docker-compose logs --tail=5 user_service

# 10. Финальный статус
echo -e "\n==================================="
echo -e "${YELLOW}Summary:${NC}"
echo "If you see 404 errors, check:"
echo "1. Controller exists: docker-compose exec user_service ls -la src/Controller/"
echo "2. Routes configured: docker-compose exec user_service php bin/console debug:router"
echo "3. Nginx config: docker-compose exec user_service_nginx cat /etc/nginx/conf.d/default.conf"
echo "==================================="