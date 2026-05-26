const mongoose = require('mongoose');

const interactionSchema = new mongoose.Schema({
  userId:    { type: String, required: true, index: true },
  productId: { type: String, required: true, index: true },
  action: {
    type: String,
    enum: ['view', 'purchase', 'like', 'cart', 'search'],
    required: true
  },
  // Weighted score per action type
  weight:   { type: Number, default: 1 },
  category: { type: String },
  tags:     [String],
  metadata: { type: mongoose.Schema.Types.Mixed, default: {} }
}, {
  timestamps: true
});

// Compound index for deduplication queries
interactionSchema.index({ userId: 1, productId: 1, action: 1 });

const Interaction = mongoose.model('Interaction', interactionSchema);

// Weights for scoring — purchase > cart > view
const ACTION_WEIGHTS = { purchase: 10, cart: 5, like: 3, view: 1, search: 0.5 };

module.exports = { Interaction, ACTION_WEIGHTS };
