const Product = require('../models/product.model');
const cache   = require('../cache/redis.client');
const logger  = require('../config/logger');
const { publishEvent } = require('../config/kafka');

const TTL_PRODUCT = parseInt(process.env.REDIS_TTL_PRODUCT) || 300;
const TTL_LIST    = parseInt(process.env.REDIS_TTL_LIST)    || 60;

// ── GET /api/products ──────────────────────────────────────────────
async function listProducts(req, res) {
  try {
    const { page = 1, limit = 12, category, search, minPrice, maxPrice, sort = '-createdAt' } = req.query;
    const cacheKey = `product:list:${JSON.stringify(req.query)}`;

    const cached = await cache.get(cacheKey);
    if (cached) {
      logger.info('Cache HIT', { cacheKey });
      return res.json({ success: true, cached: true, data: cached });
    }

    const filter = { isActive: true };
    if (category)             filter.category = category;
    if (search)               filter.$text = { $search: search };
    if (minPrice || maxPrice) filter.price = {};
    if (minPrice)             filter.price.$gte = parseFloat(minPrice);
    if (maxPrice)             filter.price.$lte = parseFloat(maxPrice);

    const skip  = (parseInt(page) - 1) * parseInt(limit);
    const [products, total] = await Promise.all([
      Product.find(filter).sort(sort).skip(skip).limit(parseInt(limit)).select('-reviews'),
      Product.countDocuments(filter)
    ]);

    const result = { products, total, page: parseInt(page), totalPages: Math.ceil(total / limit) };
    await cache.set(cacheKey, result, TTL_LIST);

    logger.info('Cache MISS — stored', { cacheKey });
    return res.json({ success: true, cached: false, data: result });
  } catch (err) {
    logger.error('listProducts error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to fetch products' });
  }
}

// ── GET /api/products/:id ──────────────────────────────────────────
async function getProduct(req, res) {
  try {
    const cacheKey = `product:${req.params.id}`;

    const cached = await cache.get(cacheKey);
    if (cached) {
      logger.info('Cache HIT', { cacheKey });
      // Publish view event for recommendation engine (fire-and-forget)
      const userId = req.headers['x-user-id'];
      if (userId) {
        publishEvent('product.viewed', userId, { userId, productId: req.params.id, action: 'view' });
      }
      return res.json({ success: true, cached: true, data: cached });
    }

    const product = await Product.findById(req.params.id);
    if (!product || !product.isActive) {
      return res.status(404).json({ success: false, message: 'Product not found' });
    }

    await cache.set(cacheKey, product, TTL_PRODUCT);
    logger.info('Cache MISS — stored', { cacheKey });

    const userId = req.headers['x-user-id'];
    if (userId) {
      publishEvent('product.viewed', userId, { userId, productId: req.params.id, action: 'view' });
    }

    return res.json({ success: true, cached: false, data: product });
  } catch (err) {
    logger.error('getProduct error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to fetch product' });
  }
}

// ── POST /api/products ─────────────────────────────────────────────
async function createProduct(req, res) {
  try {
    if (!['admin','instructor'].includes(req.headers['x-user-role'])) {
      return res.status(403).json({ success: false, message: 'Forbidden' });
    }

    const product = new Product({ ...req.body, instructorId: req.headers['x-user-id'] });
    await product.save();

    await cache.delPattern('product:list:*');   // Invalidate list cache
    logger.info('Product created', { productId: product._id });

    return res.status(201).json({ success: true, data: product });
  } catch (err) {
    logger.error('createProduct error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to create product' });
  }
}

// ── PUT /api/products/:id ──────────────────────────────────────────
async function updateProduct(req, res) {
  try {
    if (!['admin','instructor'].includes(req.headers['x-user-role'])) {
      return res.status(403).json({ success: false, message: 'Forbidden' });
    }

    const product = await Product.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
    if (!product) return res.status(404).json({ success: false, message: 'Product not found' });

    await cache.del(`product:${req.params.id}`);
    await cache.delPattern('product:list:*');
    logger.info('Product updated', { productId: req.params.id });

    return res.json({ success: true, data: product });
  } catch (err) {
    logger.error('updateProduct error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to update product' });
  }
}

// ── DELETE /api/products/:id ───────────────────────────────────────
async function deleteProduct(req, res) {
  try {
    if (req.headers['x-user-role'] !== 'admin') {
      return res.status(403).json({ success: false, message: 'Admin only' });
    }

    await Product.findByIdAndUpdate(req.params.id, { isActive: false });
    await cache.del(`product:${req.params.id}`);
    await cache.delPattern('product:list:*');
    logger.info('Product soft-deleted', { productId: req.params.id });

    return res.json({ success: true, message: 'Product deleted' });
  } catch (err) {
    logger.error('deleteProduct error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to delete product' });
  }
}

// ── POST /api/products/:id/reviews ────────────────────────────────
async function addReview(req, res) {
  try {
    const { rating, comment } = req.body;
    const userId = req.headers['x-user-id'];

    const product = await Product.findById(req.params.id);
    if (!product) return res.status(404).json({ success: false, message: 'Product not found' });

    const existing = product.reviews.find(r => r.userId === userId);
    if (existing) return res.status(409).json({ success: false, message: 'Already reviewed' });

    product.reviews.push({ userId, rating, comment });
    await product.save();

    await cache.del(`product:${req.params.id}`);
    logger.info('Review added', { productId: req.params.id, userId });

    return res.status(201).json({ success: true, data: product });
  } catch (err) {
    logger.error('addReview error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to add review' });
  }
}

module.exports = { listProducts, getProduct, createProduct, updateProduct, deleteProduct, addReview };
