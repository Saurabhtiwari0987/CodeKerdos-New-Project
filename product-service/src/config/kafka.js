const { Kafka } = require('kafkajs');
const logger = require('../config/logger');

const kafka    = new Kafka({ clientId: process.env.KAFKA_CLIENT_ID || 'product-service', brokers: (process.env.KAFKA_BROKERS || 'localhost:9092').split(',') });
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
  if (!connected) return;
  try {
    await producer.send({ topic, messages: [{ key: String(key), value: JSON.stringify({ ...payload, timestamp: new Date().toISOString() }) }] });
  } catch (err) {
    logger.error('Publish error', { topic, error: err.message });
  }
}

module.exports = { connectProducer, publishEvent };
