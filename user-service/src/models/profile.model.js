const { DataTypes } = require('sequelize');
const { sequelize } = require('../config/database');

const UserProfile = sequelize.define('UserProfile', {
  id: {
    type: DataTypes.UUID,
    defaultValue: DataTypes.UUIDV4,
    primaryKey: true
  },
  userId: {
    type: DataTypes.UUID,
    allowNull: false,
    unique: true,
    comment: 'References users.id in auth-service'
  },
  firstName:   { type: DataTypes.STRING(100), allowNull: true },
  lastName:    { type: DataTypes.STRING(100), allowNull: true },
  email:       { type: DataTypes.STRING(255), allowNull: false },
  bio:         { type: DataTypes.TEXT,        allowNull: true },
  avatarUrl:   { type: DataTypes.STRING(500), allowNull: true },
  phoneNumber: { type: DataTypes.STRING(20),  allowNull: true },
  country:     { type: DataTypes.STRING(100), allowNull: true },
  timezone:    { type: DataTypes.STRING(100), defaultValue: 'UTC' },
  preferences: {
    type: DataTypes.JSONB,
    defaultValue: { notifications: true, newsletter: false, theme: 'light' }
  },
  totalOrders:     { type: DataTypes.INTEGER, defaultValue: 0 },
  totalSpent:      { type: DataTypes.DECIMAL(10,2), defaultValue: 0 },
  isProfileComplete: { type: DataTypes.BOOLEAN, defaultValue: false }
}, {
  tableName: 'user_profiles',
  timestamps: true,
  indexes: [
    { unique: true, fields: ['userId'] },
    { fields: ['email'] }
  ]
});

module.exports = UserProfile;
