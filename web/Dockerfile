# The web image: a small nginx that runs as a normal user (not root), on port 8080.
FROM nginxinc/nginx-unprivileged:1.27-alpine

# Install security fixes released after the base image was built (fewer Trivy findings)
USER root
RUN apk upgrade --no-cache

# Our nginx settings and our page
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html /usr/share/nginx/html/index.html

# nginx-unprivileged already runs as user 101; we say it again so it's clear
USER 101
EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=3s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/healthz >/dev/null || exit 1
