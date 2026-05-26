const { Kafka } = require('kafkajs');
const { sendEmail, welcomeTemplate, orderConfirmTemplate, orderCancelledTemplate } = require('../email/email.service');
const logger = require('../config/logger');

const kafka    = new Kafka({
  clientId: process.env.KAFKA_CLIENT_ID || 'notification-service',
  brokers:  (process.env.KAFKA_BROKERS  || 'localhost:9092').split(','),
  retry: { initialRetryTime: 300, retries: 8 }
});

const consumer = kafka.consumer({
  groupId: process.env.KAFKA_GROUP_ID || 'notification-group'
});

// ── Topic handlers ─────────────────────────────────────────────────
async function handleUserRegistered(payload) {
  const { email, firstName } = payload;
  logger.info('Handling user.registered', { email });
  const template = welcomeTemplate(firstName);
  await sendEmail({ to: email, ...template });
}

async function handleOrderCreated(payload) {
  const { userEmail, orderId, totalAmount, items } = payload;
  logger.info('Handling order.created', { orderId });
  const template = orderConfirmTemplate({ orderId, totalAmount, items });
  await sendEmail({ to: userEmail, ...template });
}

async function handleOrderCancelled(payload) {
  const { userEmail, orderId, totalAmount } = payload;
  logger.info('Handling order.cancelled', { orderId });
  const template = orderCancelledTemplate({ orderId, totalAmount });
  await sendEmail({ to: userEmail, ...template });
}

const handlers = {
  'user.registered': handleUserRegistered,
  'order.created':   handleOrderCreated,
  'order.cancelled': handleOrderCancelled
};

// ── Connect & start consuming ──────────────────────────────────────
async function startConsumer() {
  try {
    await consumer.connect();
    logger.info('Kafka consumer connected');

    await consumer.subscribe({
      topics: ['user.registered', 'order.created', 'order.cancelled'],
      fromBeginning: false
    });

    await consumer.run({
      eachMessage: async ({ topic, partition, message }) => {
        try {
          const payload = JSON.parse(message.value.toString());
          logger.info('Message received', { topic, partition, offset: message.offset });

          const handler = handlers[topic];
          if (handler) {
            await handler(payload);
          } else {
            logger.warn('No handler for topic', { topic });
          }
        } catch (err) {
          logger.error('Error processing message', { topic, error: err.message });
          // Don't throw — consumer should keep running
        }
      }
    });

    logger.info('Kafka consumer running', { topics: Object.keys(handlers) });
  } catch (err) {
    logger.error('Kafka consumer failed to start', { error: err.message });
    // Retry after delay
    setTimeout(startConsumer, 10000);
  }
}

async function stopConsumer() {
  await consumer.disconnect();
  logger.info('Kafka consumer disconnected');
}

module.exports = { startConsumer, stopConsumer };
