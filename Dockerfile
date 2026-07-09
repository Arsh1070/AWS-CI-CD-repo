FROM node:20-alpine

ARG NODE_ENV=development
ENV NODE_ENV=${NODE_ENV}

WORKDIR /app

COPY package*.json ./
RUN npm install

COPY . .
# Pull in the right .env file based on build arg (development | production)
COPY .env.${NODE_ENV} .env

# EXPOSE 3000 8080

CMD ["node", "src/index.js"]
