const mongoose = require('mongoose');

const reviewSchema = new mongoose.Schema({
  userId:    { type: String, required: true },
  rating:    { type: Number, min: 1, max: 5, required: true },
  comment:   { type: String, maxlength: 1000 },
  createdAt: { type: Date, default: Date.now }
});

const productSchema = new mongoose.Schema({
  title:       { type: String, required: true, trim: true, maxlength: 200 },
  description: { type: String, required: true, maxlength: 5000 },
  price:       { type: Number, required: true, min: 0 },
  category:    { type: String, required: true, enum: ['course', 'book', 'software', 'hardware', 'other'] },
  tags:        [{ type: String, trim: true }],
  mediaUrl:    { type: String },
  thumbnailUrl:{ type: String },
  instructorId:{ type: String },
  isActive:    { type: Boolean, default: true },
  stock:       { type: Number, default: -1 },   // -1 = unlimited (digital)
  reviews:     [reviewSchema],
  avgRating:   { type: Number, default: 0 },
  totalSales:  { type: Number, default: 0 },
  metadata:    { type: mongoose.Schema.Types.Mixed, default: {} }
}, {
  timestamps: true,
  toJSON: { virtuals: true }
});

productSchema.index({ title: 'text', description: 'text', tags: 'text' });
productSchema.index({ category: 1 });
productSchema.index({ isActive: 1 });
productSchema.index({ price: 1 });

productSchema.pre('save', function(next) {
  if (this.reviews.length > 0) {
    const total = this.reviews.reduce((sum, r) => sum + r.rating, 0);
    this.avgRating = +(total / this.reviews.length).toFixed(1);
  }
  next();
});

module.exports = mongoose.model('Product', productSchema);
