const { createClient } = require('redis');
const logger = require('../config/logger');

let client;
let isConnected = false;

async function connectRedis() {
  client = createClient({
    socket: {
      host: process.env.REDIS_HOST || 'localhost',
      port: parseInt(process.env.REDIS_PORT) || 6379
    },
    password: process.env.REDIS_PASSWORD || undefined
  });

  client.on('error',   err  => logger.error('Redis error', { error: err.message }));
  client.on('connect', ()   => logger.info('Redis connected'));
  client.on('reconnecting', () => logger.warn('Redis reconnecting'));

  try {
    await client.connect();
    isConnected = true;
  } catch (err) {
    logger.error('Redis connection failed — caching disabled', { error: err.message });
  }
}

async function get(key) {
  if (!isConnected) return null;
  try {
    const val = await client.get(key);
    return val ? JSON.parse(val) : null;
  } catch (err) {
    logger.error('Redis GET error', { key, error: err.message });
    return null;
  }
}

async function set(key, value, ttl) {
  if (!isConnected) return;
  try {
    await client.setEx(key, ttl, JSON.stringify(value));
  } catch (err) {
    logger.error('Redis SET error', { key, error: err.message });
  }
}

async function del(key) {
  if (!isConnected) return;
  try {
    await client.del(key);
  } catch (err) {
    logger.error('Redis DEL error', { key, error: err.message });
  }
}

async function delPattern(pattern) {
  if (!isConnected) return;
  try {
    const keys = await client.keys(pattern);
    if (keys.length > 0) await client.del(keys);
  } catch (err) {
    logger.error('Redis DEL pattern error', { pattern, error: err.message });
  }
}

module.exports = { connectRedis, get, set, del, delPattern };
