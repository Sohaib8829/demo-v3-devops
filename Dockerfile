#INSTALLING DEPENDENCIES
FROM php:8.5-alpine AS deps
#TOOLS FOR RUNNING COMPOSER
RUN apk add --no-cache git unzip 
#COPYING COMPOSER FROM DIFF IMAGE
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist

#GENERATING BUILD FILES
FROM deps AS wayfinder 
COPY . ./
RUN composer dump-autoload --no-dev
RUN php artisan wayfinder:generate

#INSTALLING NODEJS DEPS
FROM node:22-alpine AS frontend
WORKDIR /app
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
RUN npm install -g pnpm@11
RUN pnpm install --frozen-lockfile
COPY . .
COPY --from=wayfinder /app/resources/js/wayfinder ./resources/js/wayfinder
ARG VITE_REVERB_APP_KEY
ARG VITE_REVERB_HOST
ARG VITE_REVERB_PORT
ARG VITE_REVERB_SCHEME
RUN pnpm run build

#PRODUCTION STAGE
FROM php:8.5-fpm-alpine AS prod
WORKDIR /app
RUN docker-php-ext-install pdo_mysql pcntl
RUN apk add --no-cache --virtual .build-deps $PHPIZE_DEPS \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && apk del .build-deps
COPY --from=wayfinder --chown=www-data:www-data /app ./
COPY --from=frontend --chown=www-data:www-data /app/public/build ./public/build
RUN apk upgrade --no-cache
USER www-data
EXPOSE 9000
CMD ["php-fpm"]

#WEB SERVER STAGE
FROM nginx:1.30-alpine AS web
RUN apk upgrade --no-cache
COPY --from=wayfinder /app/public /app/public
COPY --from=frontend /app/public/build /app/public/build
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
