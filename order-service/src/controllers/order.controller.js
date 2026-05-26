const { Order, OrderItem } = require('../models/order.model');
const { publishEvent }     = require('../kafka/producer');
const logger               = require('../config/logger');

// ── POST /api/orders ───────────────────────────────────────────────
async function createOrder(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    const { items, paymentMethod, notes } = req.body;

    if (!items || !Array.isArray(items) || items.length === 0) {
      return res.status(400).json({ success: false, message: 'Order must have at least one item' });
    }

    // Calculate total
    const totalAmount = items.reduce((sum, item) => {
      const lineTotal = parseFloat(item.unitPrice) * parseInt(item.quantity);
      return sum + lineTotal;
    }, 0);

    // Create order in a transaction
    const order = await Order.create({
      userId,
      totalAmount: totalAmount.toFixed(2),
      paymentMethod,
      notes,
      status: 'confirmed',
      paymentStatus: paymentMethod ? 'paid' : 'unpaid'
    });

    const orderItems = await OrderItem.bulkCreate(
      items.map(item => ({
        orderId:      order.id,
        productId:    item.productId,
        productTitle: item.productTitle || 'Product',
        quantity:     item.quantity,
        unitPrice:    item.unitPrice,
        totalPrice:   (parseFloat(item.unitPrice) * parseInt(item.quantity)).toFixed(2)
      }))
    );

    // Publish event — Notification + Recommendation will consume
    await publishEvent('order.created', order.id, {
      orderId:      order.id,
      userId,
      userEmail:    req.headers['x-user-email'],
      totalAmount:  order.totalAmount,
      currency:     order.currency,
      status:       order.status,
      items: items.map(i => ({
        productId:    i.productId,
        productTitle: i.productTitle,
        quantity:     i.quantity,
        unitPrice:    i.unitPrice
      }))
    });

    logger.info('Order created', { orderId: order.id, userId, totalAmount });
    return res.status(201).json({ success: true, data: { ...order.toJSON(), items: orderItems } });
  } catch (err) {
    logger.error('createOrder error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to create order' });
  }
}

// ── GET /api/orders ────────────────────────────────────────────────
async function listOrders(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    const role   = req.headers['x-user-role'];
    const page   = parseInt(req.query.page)  || 1;
    const limit  = parseInt(req.query.limit) || 10;
    const offset = (page - 1) * limit;

    const where = role === 'admin' ? {} : { userId };
    if (req.query.status) where.status = req.query.status;

    const { count, rows } = await Order.findAndCountAll({
      where,
      include: [{ model: OrderItem, as: 'items' }],
      order: [['createdAt', 'DESC']],
      limit,
      offset
    });

    return res.json({
      success: true,
      data: { orders: rows, total: count, page, totalPages: Math.ceil(count / limit) }
    });
  } catch (err) {
    logger.error('listOrders error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to fetch orders' });
  }
}

// ── GET /api/orders/:id ────────────────────────────────────────────
async function getOrder(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    const role   = req.headers['x-user-role'];

    const order = await Order.findByPk(req.params.id, {
      include: [{ model: OrderItem, as: 'items' }]
    });

    if (!order) return res.status(404).json({ success: false, message: 'Order not found' });
    if (role !== 'admin' && order.userId !== userId) {
      return res.status(403).json({ success: false, message: 'Forbidden' });
    }

    return res.json({ success: true, data: order });
  } catch (err) {
    logger.error('getOrder error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to fetch order' });
  }
}

// ── PATCH /api/orders/:id/cancel ───────────────────────────────────
async function cancelOrder(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    const order  = await Order.findByPk(req.params.id);

    if (!order) return res.status(404).json({ success: false, message: 'Order not found' });
    if (order.userId !== userId && req.headers['x-user-role'] !== 'admin') {
      return res.status(403).json({ success: false, message: 'Forbidden' });
    }
    if (['completed','cancelled'].includes(order.status)) {
      return res.status(400).json({ success: false, message: `Cannot cancel a ${order.status} order` });
    }

    await order.update({ status: 'cancelled' });

    await publishEvent('order.cancelled', order.id, {
      orderId: order.id,
      userId,
      userEmail: req.headers['x-user-email'],
      totalAmount: order.totalAmount
    });

    logger.info('Order cancelled', { orderId: order.id, userId });
    return res.json({ success: true, message: 'Order cancelled', data: order });
  } catch (err) {
    logger.error('cancelOrder error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to cancel order' });
  }
}

// ── GET /api/orders/stats (admin) ──────────────────────────────────
async function getStats(req, res) {
  try {
    if (req.headers['x-user-role'] !== 'admin') {
      return res.status(403).json({ success: false, message: 'Admin only' });
    }
    const { sequelize } = require('../config/database');
    const stats = await sequelize.query(
      `SELECT status, COUNT(*) as count, SUM("totalAmount") as revenue
       FROM orders GROUP BY status`,
      { type: sequelize.QueryTypes.SELECT }
    );
    return res.json({ success: true, data: stats });
  } catch (err) {
    logger.error('getStats error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to fetch stats' });
  }
}

module.exports = { createOrder, listOrders, getOrder, cancelOrder, getStats };
