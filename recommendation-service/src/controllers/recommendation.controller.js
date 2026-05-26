const { getRecommendations, getTrending, recordInteraction } = require('../engine/recommend');
const logger = require('../config/logger');

// ── GET /api/recommendations ───────────────────────────────────────
async function recommend(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    if (!userId) return res.status(401).json({ success: false, message: 'User ID required' });

    const recs = await getRecommendations(userId);
    return res.json({ success: true, data: { recommendations: recs, count: recs.length } });
  } catch (err) {
    logger.error('recommend error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to get recommendations' });
  }
}

// ── GET /api/recommendations/trending ─────────────────────────────
async function trending(req, res) {
  try {
    const limit = parseInt(req.query.limit) || 10;
    const recs  = await getTrending(limit);
    return res.json({ success: true, data: { trending: recs, count: recs.length } });
  } catch (err) {
    logger.error('trending error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to get trending' });
  }
}

// ── POST /api/recommendations/interact ────────────────────────────
async function interact(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    const { productId, action, category, tags } = req.body;
    if (!productId || !action) {
      return res.status(400).json({ success: false, message: 'productId and action required' });
    }
    await recordInteraction({ userId, productId, action, category, tags });
    return res.json({ success: true, message: 'Interaction recorded' });
  } catch (err) {
    logger.error('interact error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to record interaction' });
  }
}

module.exports = { recommend, trending, interact };
