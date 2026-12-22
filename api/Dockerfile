# ---- Stage 1: build. Install only the production libraries ----
FROM node:24-alpine AS build
WORKDIR /src
COPY package.json package-lock.json ./
# npm ci installs the exact versions in package-lock.json; --omit=dev skips test tools
RUN npm ci --omit=dev

# ---- Stage 2: run. A clean image with only the app and its libraries ----
FROM node:24-alpine
WORKDIR /app

# Install security fixes released after the base image was built (fewer Trivy findings)
RUN apk upgrade --no-cache

# A normal user with a number ID (Kubernetes can check "not root" only with a number)
RUN addgroup -g 10001 app && adduser -u 10001 -G app -D -H app

# Copy the installed libraries from stage 1, then our code
COPY --from=build /src/node_modules ./node_modules
COPY --chown=app:app package.json app.js server.js ./

ENV NODE_ENV=production
USER 10001:10001
EXPOSE 8000

HEALTHCHECK --interval=15s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8000/health >/dev/null || exit 1

# Start node directly (not "npm start"), so it gets the stop signal from Kubernetes
CMD ["node", "server.js"]
