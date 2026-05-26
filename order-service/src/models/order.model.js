const { DataTypes } = require('sequelize');
const { sequelize } = require('../config/database');

const Order = sequelize.define('Order', {
  id: {
    type: DataTypes.UUID,
    defaultValue: DataTypes.UUIDV4,
    primaryKey: true
  },
  userId:      { type: DataTypes.UUID, allowNull: false },
  status: {
    type: DataTypes.ENUM('pending','confirmed','processing','completed','cancelled','refunded'),
    defaultValue: 'pending'
  },
  totalAmount: { type: DataTypes.DECIMAL(10,2), allowNull: false },
  currency:    { type: DataTypes.STRING(3), defaultValue: 'USD' },
  paymentStatus: {
    type: DataTypes.ENUM('unpaid','paid','refunded'),
    defaultValue: 'unpaid'
  },
  paymentMethod: { type: DataTypes.STRING(50), allowNull: true },
  notes:         { type: DataTypes.TEXT, allowNull: true },
  metadata:      { type: DataTypes.JSONB, defaultValue: {} }
}, {
  tableName: 'orders',
  timestamps: true,
  indexes: [
    { fields: ['userId'] },
    { fields: ['status'] },
    { fields: ['createdAt'] }
  ]
});

const OrderItem = sequelize.define('OrderItem', {
  id: {
    type: DataTypes.UUID,
    defaultValue: DataTypes.UUIDV4,
    primaryKey: true
  },
  orderId:      { type: DataTypes.UUID, allowNull: false },
  productId:    { type: DataTypes.STRING, allowNull: false },
  productTitle: { type: DataTypes.STRING, allowNull: false },
  quantity:     { type: DataTypes.INTEGER, defaultValue: 1 },
  unitPrice:    { type: DataTypes.DECIMAL(10,2), allowNull: false },
  totalPrice:   { type: DataTypes.DECIMAL(10,2), allowNull: false }
}, {
  tableName: 'order_items',
  timestamps: false
});

Order.hasMany(OrderItem, { foreignKey: 'orderId', as: 'items' });
OrderItem.belongsTo(Order, { foreignKey: 'orderId' });

module.exports = { Order, OrderItem };
