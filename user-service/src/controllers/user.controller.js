const UserProfile = require('../models/profile.model');
const logger      = require('../config/logger');

// ── GET /api/users/profile ─────────────────────────────────────────
async function getProfile(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    let profile  = await UserProfile.findOne({ where: { userId } });

    if (!profile) {
      // Auto-create profile stub from headers (set by gateway)
      profile = await UserProfile.create({
        userId,
        email:     req.headers['x-user-email'] || '',
        firstName: '',
        lastName:  ''
      });
    }
    return res.json({ success: true, data: profile });
  } catch (err) {
    logger.error('getProfile error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to fetch profile' });
  }
}

// ── PUT /api/users/profile ─────────────────────────────────────────
async function updateProfile(req, res) {
  try {
    const userId   = req.headers['x-user-id'];
    const allowed  = ['firstName','lastName','bio','avatarUrl','phoneNumber','country','timezone','preferences'];
    const updates  = {};
    allowed.forEach(k => { if (req.body[k] !== undefined) updates[k] = req.body[k]; });

    const [, [profile]] = await UserProfile.update(updates, {
      where: { userId },
      returning: true
    });

    if (!profile) {
      return res.status(404).json({ success: false, message: 'Profile not found' });
    }

    // Check completeness
    const isComplete = !!(profile.firstName && profile.lastName && profile.bio);
    await profile.update({ isProfileComplete: isComplete });

    logger.info('Profile updated', { userId });
    return res.json({ success: true, data: profile });
  } catch (err) {
    logger.error('updateProfile error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to update profile' });
  }
}

// ── GET /api/users/:userId (internal — called by other services) ───
async function getUserById(req, res) {
  try {
    const profile = await UserProfile.findOne({ where: { userId: req.params.userId } });
    if (!profile) return res.status(404).json({ success: false, message: 'User not found' });
    return res.json({ success: true, data: profile });
  } catch (err) {
    logger.error('getUserById error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to fetch user' });
  }
}

// ── GET /api/users (admin only) ───────────────────────────────────
async function listUsers(req, res) {
  try {
    if (req.headers['x-user-role'] !== 'admin') {
      return res.status(403).json({ success: false, message: 'Forbidden' });
    }
    const page  = parseInt(req.query.page)  || 1;
    const limit = parseInt(req.query.limit) || 20;
    const offset = (page - 1) * limit;

    const { count, rows } = await UserProfile.findAndCountAll({
      limit, offset,
      order: [['createdAt', 'DESC']]
    });

    return res.json({
      success: true,
      data: { users: rows, total: count, page, totalPages: Math.ceil(count / limit) }
    });
  } catch (err) {
    logger.error('listUsers error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to list users' });
  }
}

// ── DELETE /api/users/profile (soft delete via auth service) ───────
async function deleteProfile(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    await UserProfile.update({ isProfileComplete: false }, { where: { userId } });
    logger.info('Profile deactivated', { userId });
    return res.json({ success: true, message: 'Profile deactivated' });
  } catch (err) {
    logger.error('deleteProfile error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to delete profile' });
  }
}

module.exports = { getProfile, updateProfile, getUserById, listUsers, deleteProfile };
