# Backend service — internal only (external_enabled = false in Terraform).
# Plain Node.js with no nginx/WAF layer: this container is never reached
# from the public internet — only the frontend container calls it internally.

FROM node:18-alpine

WORKDIR /app

# Copy dependency manifest first for layer caching
COPY package*.json ./
RUN npm install --production

# Copy source
COPY . .

EXPOSE 4000

CMD ["node", "index.js"]
