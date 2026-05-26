const axios    = require('axios');
const { Interaction, ACTION_WEIGHTS } = require('../models/interaction.model');
const logger   = require('../config/logger');

// ── Record a user interaction ──────────────────────────────────────
async function recordInteraction({ userId, productId, action, category, tags, metadata }) {
  const weight = ACTION_WEIGHTS[action] || 1;
  await Interaction.create({ userId, productId, action, weight, category, tags, metadata });
}

// ── Collaborative filtering: find users with similar tastes ────────
async function getSimilarUsers(userId, limit = 10) {
  // Get products this user interacted with
  const userProducts = await Interaction.distinct('productId', { userId });
  if (userProducts.length === 0) return [];

  // Find other users who also interacted with those products
  const similarUsers = await Interaction.aggregate([
    { $match: { productId: { $in: userProducts }, userId: { $ne: userId } } },
    { $group: { _id: '$userId', overlap: { $sum: '$weight' } } },
    { $sort: { overlap: -1 } },
    { $limit: limit }
  ]);

  return similarUsers.map(u => u._id);
}

// ── Get products that similar users liked but current user hasn't seen
async function getCollaborativeRecommendations(userId, limit = 10) {
  const seen = await Interaction.distinct('productId', { userId });
  const similarUsers = await getSimilarUsers(userId, 20);

  if (similarUsers.length === 0) return [];

  const recommendations = await Interaction.aggregate([
    {
      $match: {
        userId:    { $in: similarUsers },
        productId: { $nin: seen }
      }
    },
    {
      $group: {
        _id:   '$productId',
        score: { $sum: '$weight' },
        count: { $sum: 1 }
      }
    },
    { $sort: { score: -1 } },
    { $limit: limit }
  ]);

  return recommendations.map(r => ({ productId: r._id, score: r.score, reason: 'collaborative' }));
}

// ── Content-based: recommend from same categories user liked ───────
async function getContentBasedRecommendations(userId, limit = 10) {
  const seen = await Interaction.distinct('productId', { userId });

  // Find favourite categories
  const categories = await Interaction.aggregate([
    { $match: { userId } },
    { $group: { _id: '$category', score: { $sum: '$weight' } } },
    { $sort: { score: -1 } },
    { $limit: 3 }
  ]);

  if (categories.length === 0) return [];

  const topCats = categories.map(c => c._id).filter(Boolean);

  const recs = await Interaction.aggregate([
    { $match: { category: { $in: topCats }, productId: { $nin: seen }, userId: { $ne: userId } } },
    { $group: { _id: '$productId', score: { $sum: '$weight' }, category: { $first: '$category' } } },
    { $sort: { score: -1 } },
    { $limit: limit }
  ]);

  return recs.map(r => ({ productId: r._id, score: r.score, reason: 'content-based', category: r.category }));
}

// ── Trending: most interacted products in last 7 days ─────────────
async function getTrending(limit = 10) {
  const since = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);
  const trending = await Interaction.aggregate([
    { $match: { createdAt: { $gte: since } } },
    { $group: { _id: '$productId', score: { $sum: '$weight' }, interactions: { $sum: 1 } } },
    { $sort: { score: -1 } },
    { $limit: limit }
  ]);
  return trending.map(r => ({ productId: r._id, score: r.score, reason: 'trending' }));
}

// ── Merge and deduplicate recommendations ─────────────────────────
async function getRecommendations(userId) {
  const [collaborative, contentBased, trending] = await Promise.all([
    getCollaborativeRecommendations(userId, 8),
    getContentBasedRecommendations(userId, 8),
    getTrending(5)
  ]);

  // Merge with deduplication — higher score wins
  const seen    = new Set();
  const merged  = [];

  for (const rec of [...collaborative, ...contentBased, ...trending]) {
    if (!seen.has(rec.productId)) {
      seen.add(rec.productId);
      merged.push(rec);
    }
  }

  // Sort merged results by score desc
  merged.sort((a, b) => b.score - a.score);

  logger.info('Recommendations generated', {
    userId,
    collaborative: collaborative.length,
    contentBased:  contentBased.length,
    trending:      trending.length,
    total:         merged.length
  });

  return merged.slice(0, 12);
}

module.exports = { recordInteraction, getRecommendations, getTrending };
