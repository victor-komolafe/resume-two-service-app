# ---- Stage 1: build ----
# The Composer image has PHP plus Composer and its tools: needed only to install dependencies.
FROM composer:2 AS build
WORKDIR /app

# Install dependencies first, in their own layer, so they are cached until composer.lock changes.
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --no-interaction --prefer-dist

# Then the app code, and an optimised autoloader (also runs package discovery).
COPY . .
RUN composer dump-autoload --optimize --no-dev

# ---- Stage 2: final ----
# Small Alpine PHP runtime: no Composer, no dev dependencies, no build tools.
FROM php:8.4-cli-alpine AS final
WORKDIR /app
COPY --from=build /app /app

# Laravel writes logs/cache here; run as the unprivileged www-data user, not root.
RUN chown -R www-data:www-data storage bootstrap/cache
USER www-data

ENV PHP_CLI_SERVER_WORKERS=4
EXPOSE 8080
CMD ["php", "artisan", "serve", "--host=0.0.0.0", "--port=8080"]
