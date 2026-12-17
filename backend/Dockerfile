FROM node:22-slim
WORKDIR /app
COPY backend/ backend/
COPY admin/ admin/
WORKDIR /app/backend
ENV NODE_ENV=production HOST=0.0.0.0 PORT=8787 DATABASE_PATH=/data/shieldly.sqlite
VOLUME /data
EXPOSE 8787
USER node
CMD ["node", "src/index.js"]
