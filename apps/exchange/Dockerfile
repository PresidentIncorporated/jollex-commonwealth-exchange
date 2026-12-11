FROM node:24-alpine AS build
WORKDIR /app
RUN npm install -g pnpm@9
COPY . .
RUN pnpm install --frozen-lockfile
RUN pnpm --filter exchange build
RUN pnpm --filter exchange deploy --prod /deploy

FROM node:24-alpine
WORKDIR /app
ENV NODE_ENV=production PORT=3000
COPY --from=build /deploy .
COPY --from=build /app/apps/exchange/build ./build
EXPOSE 3000
CMD ["node", "build"]
