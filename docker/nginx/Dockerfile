FROM ubuntu:24.04

# Установка nginx
RUN apt-get update && apt-get install -y \
    nginx \
    curl \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Удалить дефолтный конфиг
RUN rm -f /etc/nginx/sites-enabled/default

# Создать директорию для логов
RUN mkdir -p /var/log/nginx

# Expose порт
EXPOSE 80

# Запуск nginx
CMD ["nginx", "-g", "daemon off;"]