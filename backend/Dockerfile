# Fynx API — production image.
#
# Two stages so the shipped image carries no compiler, no dev dependencies and
# no source: the smaller the image, the less there is to go wrong in it and the
# faster a deploy rolls.
#
# Node 22 on Alpine. Prisma needs OpenSSL, which Alpine does not ship by
# default, so it is installed explicitly in both stages — the engine is
# downloaded at generate time in the builder and copied with node_modules.

FROM node:22-alpine AS builder
RUN apk add --no-cache openssl
WORKDIR /app

# Dependencies first, in their own layer: they change far less often than the
# source, so a code-only change reuses this layer.
COPY package.json package-lock.json ./
RUN npm ci

COPY prisma ./prisma
RUN npx prisma generate

COPY tsconfig.json nest-cli.json ./
COPY src ./src
RUN npm run build

# Drop everything only the build needed, so the next stage copies a production
# tree rather than pruning one.
RUN npm prune --omit=dev


FROM node:22-alpine AS runner
RUN apk add --no-cache openssl
WORKDIR /app

ENV NODE_ENV=production
# The platform overrides this; 3000 is what the app's dev config expects.
ENV PORT=3000

COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/prisma ./prisma
COPY package.json ./

# Not root. A compromised process should not own the filesystem it runs on.
USER node

EXPOSE 3000

# Migrations run on start, before the server accepts a request: the schema the
# code expects is not optional. `migrate deploy` applies pending migrations and
# nothing else — it never generates, never resets, and is safe to run again.
#
# It needs DIRECT_URL (the Neon endpoint without `-pooler`): DDL takes advisory
# locks that a transaction-mode pooler will not hold.
CMD ["sh", "-c", "npx prisma migrate deploy && node dist/main"]
