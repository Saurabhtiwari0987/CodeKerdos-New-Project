const { Kafka } = require('kafkajs');
const logger = require('../config/logger');

const kafka    = new Kafka({ clientId: process.env.KAFKA_CLIENT_ID || 'order-service', brokers: (process.env.KAFKA_BROKERS || 'localhost:9092').split(',') });
const producer = kafka.producer();
let connected  = false;

async function connectProducer() {
  try {
    await producer.connect();
    connected = true;
    logger.info('Kafka producer connected');
  } catch (err) {
    logger.error('Kafka producer failed', { error: err.message });
  }
}

async function publishEvent(topic, key, payload) {
  if (!connected) { logger.warn('Kafka not connected, skipping event'); return; }
  try {
    await producer.send({ topic, messages: [{ key: String(key), value: JSON.stringify({ ...payload, timestamp: new Date().toISOString() }) }] });
    logger.info('Event published', { topic, key });
  } catch (err) {
    logger.error('Publish failed', { topic, error: err.message });
  }
}

module.exports = { connectProducer, publishEvent };
