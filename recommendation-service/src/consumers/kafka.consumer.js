const { Kafka } = require('kafkajs');
const { recordInteraction } = require('../engine/recommend');
const logger = require('../config/logger');

const kafka    = new Kafka({ clientId: process.env.KAFKA_CLIENT_ID || 'recommendation-service', brokers: (process.env.KAFKA_BROKERS || 'localhost:9092').split(',') });
const consumer = kafka.consumer({ groupId: process.env.KAFKA_GROUP_ID || 'recommendation-group' });

async function handleOrderCreated(payload) {
  const { userId, items = [] } = payload;
  for (const item of items) {
    await recordInteraction({
      userId,
      productId: item.productId,
      action:    'purchase',
      metadata:  { orderId: payload.orderId, unitPrice: item.unitPrice }
    });
    logger.info('Recorded purchase interaction', { userId, productId: item.productId });
  }
}

async function handleProductViewed(payload) {
  const { userId, productId } = payload;
  await recordInteraction({ userId, productId, action: 'view' });
  logger.info('Recorded view interaction', { userId, productId });
}

async function handleUserRegistered(payload) {
  // Placeholder — could seed preferences from signup data
  logger.info('New user registered', { userId: payload.userId });
}

const handlers = {
  'order.created':   handleOrderCreated,
  'product.viewed':  handleProductViewed,
  'user.registered': handleUserRegistered
};

async function startConsumer() {
  try {
    await consumer.connect();
    await consumer.subscribe({ topics: Object.keys(handlers), fromBeginning: false });
    await consumer.run({
      eachMessage: async ({ topic, message }) => {
        try {
          const payload = JSON.parse(message.value.toString());
          const handler = handlers[topic];
          if (handler) await handler(payload);
        } catch (err) {
          logger.error('Error processing message', { topic, error: err.message });
        }
      }
    });
    logger.info('Kafka consumer running (recommendation)');
  } catch (err) {
    logger.error('Consumer failed to start', { error: err.message });
    setTimeout(startConsumer, 10000);
  }
}

module.exports = { startConsumer };
