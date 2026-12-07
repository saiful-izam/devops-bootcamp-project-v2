# syntax=docker/dockerfile:1

# ---- Build stage: install deps, run the pre-flight gate, build the static site ----
FROM node:22-alpine AS build
WORKDIR /app

# Install dependencies first so this layer is cached when only source changes.
COPY package.json package-lock.json ./
RUN npm ci

COPY . .

# `npm test` validates ship.config.json and aborts the build on a bad config.
RUN npm test && npm run build

# ---- Runtime stage: serve the built static files with nginx ----
FROM nginx:1.27-alpine AS runtime

COPY --from=build /app/dist /usr/share/nginx/html

EXPOSE 80
