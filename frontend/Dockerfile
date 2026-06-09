# Frontend service — public-facing (external_enabled = true in Terraform).
# Uses the OWASP ModSecurity CRS nginx base image so WAF protection is
# built into this container, not duplicated per-app. nginx (port 8080)
# proxies to the Node.js server (port 3000) internally within the container.

FROM owasp/modsecurity-crs:nginx-alpine

USER root
WORKDIR /app

ENV CURL_CA_BUNDLE=""
ENV SSL_CERT_FILE=""

# Install Node.js and npm alongside the existing nginx install
RUN apk update && apk add --no-cache nodejs npm

# Install dependencies first (Docker layer cache optimisation)
COPY package*.json ./
RUN if [ -f "package.json" ]; then npm install --production; fi

# Copy frontend source
COPY . .

# Build the container entrypoint:
#   1. Start Node.js frontend server on internal port 3000
#   2. Configure nginx+ModSecurity to proxy :8080 → :3000
#   3. Hand off to the official CRS entrypoint (starts nginx in foreground)
RUN echo '#!/bin/sh'                                                                    > /app-entrypoint.sh && \
    echo 'NODE_PORT=${PORT:-3000}'                                                     >> /app-entrypoint.sh && \
    echo 'APP_NAME=${APP_NAME:-deployment-platform}'                                   >> /app-entrypoint.sh && \
    echo 'echo "Starting frontend Node.js on internal port: $NODE_PORT"'               >> /app-entrypoint.sh && \
    echo 'APP_NAME=$APP_NAME PORT=$NODE_PORT node src/index.js &'                      >> /app-entrypoint.sh && \
    echo '# Point ModSecurity nginx reverse-proxy at the Node.js process'              >> /app-entrypoint.sh && \
    echo 'export BACKEND=http://127.0.0.1:$NODE_PORT'                                  >> /app-entrypoint.sh && \
    echo 'export SEC_RULE_ENGINE=On'                                                   >> /app-entrypoint.sh && \
    echo 'export PORT=8080'                                                            >> /app-entrypoint.sh && \
    echo 'exec /docker-entrypoint.sh nginx -g "daemon off;"'                           >> /app-entrypoint.sh && \
    chmod +x /app-entrypoint.sh

# nginx (ModSecurity WAF) listens on 8080 — this is the Container Apps target_port
EXPOSE 8080

ENTRYPOINT ["/app-entrypoint.sh"]
