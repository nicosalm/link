FROM node:20-alpine AS base
WORKDIR /app

COPY package.json ./
RUN npm install -g "$(node -p "require('./package.json').packageManager")"

FROM base AS deps

COPY pnpm-lock.yaml .npmrc ./
RUN apk add --no-cache python3 make g++ && \
    pnpm install --frozen-lockfile && \
    apk del python3 make g++

FROM base AS builder

COPY --from=deps /app/node_modules ./node_modules
COPY . .

ARG COMMIT_HASH=unknown
ENV COMMIT_HASH=${COMMIT_HASH}
RUN pnpm build && pnpm prune --prod

FROM node:20-alpine AS runner
WORKDIR /app

RUN mkdir -p /app/data

COPY --from=builder /app/build ./build
COPY --from=builder /app/node_modules ./node_modules
EXPOSE 3000

ARG COMMIT_HASH=unknown
ENV NODE_ENV=production
ENV COMMIT_HASH=${COMMIT_HASH}

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:3000/health || exit 1

CMD ["node", "build"]
