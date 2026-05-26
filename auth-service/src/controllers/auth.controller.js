const bcrypt      = require('bcryptjs');
const jwt         = require('jsonwebtoken');
const User        = require('../models/user.model');
const { publishEvent } = require('../config/kafka');
const logger      = require('../config/logger');

// ── helpers ────────────────────────────────────────────────────────
function generateAccessToken(user) {
  return jwt.sign(
    { id: user.id, email: user.email, role: user.role },
    process.env.JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }
  );
}

function generateRefreshToken(user) {
  return jwt.sign(
    { id: user.id },
    process.env.JWT_SECRET,
    { expiresIn: process.env.JWT_REFRESH_EXPIRES_IN || '30d' }
  );
}

function safeUser(user) {
  const { password, refreshToken, ...safe } = user.toJSON();
  return safe;
}

// ── POST /api/auth/register ────────────────────────────────────────
async function register(req, res) {
  try {
    const { email, password, firstName, lastName, role } = req.body;

    const existing = await User.findOne({ where: { email } });
    if (existing) {
      return res.status(409).json({ success: false, message: 'Email already registered' });
    }

    const salt     = await bcrypt.genSalt(12);
    const hashed   = await bcrypt.hash(password, salt);
    const user     = await User.create({ email, password: hashed, firstName, lastName, role });

    const accessToken  = generateAccessToken(user);
    const refreshToken = generateRefreshToken(user);

    await user.update({ refreshToken, lastLoginAt: new Date() });

    // Publish event for Notification + Recommendation services
    await publishEvent('user.registered', user.id, {
      userId:    user.id,
      email:     user.email,
      firstName: user.firstName,
      lastName:  user.lastName,
      role:      user.role
    });

    logger.info('User registered', { userId: user.id, email: user.email });

    return res.status(201).json({
      success: true,
      message: 'Registration successful',
      data: {
        user:         safeUser(user),
        accessToken,
        refreshToken
      }
    });
  } catch (err) {
    logger.error('Register error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Registration failed' });
  }
}

// ── POST /api/auth/login ───────────────────────────────────────────
async function login(req, res) {
  try {
    const { email, password } = req.body;

    const user = await User.findOne({ where: { email, isActive: true } });
    if (!user) {
      return res.status(401).json({ success: false, message: 'Invalid credentials' });
    }

    const valid = await bcrypt.compare(password, user.password);
    if (!valid) {
      return res.status(401).json({ success: false, message: 'Invalid credentials' });
    }

    const accessToken  = generateAccessToken(user);
    const refreshToken = generateRefreshToken(user);
    await user.update({ refreshToken, lastLoginAt: new Date() });

    logger.info('User logged in', { userId: user.id });

    return res.json({
      success: true,
      message: 'Login successful',
      data: { user: safeUser(user), accessToken, refreshToken }
    });
  } catch (err) {
    logger.error('Login error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Login failed' });
  }
}

// ── POST /api/auth/refresh ─────────────────────────────────────────
async function refresh(req, res) {
  try {
    const { refreshToken } = req.body;
    let decoded;
    try {
      decoded = jwt.verify(refreshToken, process.env.JWT_SECRET);
    } catch {
      return res.status(401).json({ success: false, message: 'Invalid refresh token' });
    }

    const user = await User.findOne({ where: { id: decoded.id, refreshToken, isActive: true } });
    if (!user) {
      return res.status(401).json({ success: false, message: 'Refresh token revoked' });
    }

    const newAccessToken  = generateAccessToken(user);
    const newRefreshToken = generateRefreshToken(user);
    await user.update({ refreshToken: newRefreshToken });

    return res.json({
      success: true,
      data: { accessToken: newAccessToken, refreshToken: newRefreshToken }
    });
  } catch (err) {
    logger.error('Refresh error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Token refresh failed' });
  }
}

// ── POST /api/auth/logout ──────────────────────────────────────────
async function logout(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    if (userId) {
      await User.update({ refreshToken: null }, { where: { id: userId } });
      logger.info('User logged out', { userId });
    }
    return res.json({ success: true, message: 'Logged out successfully' });
  } catch (err) {
    logger.error('Logout error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Logout failed' });
  }
}

// ── GET /api/auth/me ───────────────────────────────────────────────
async function me(req, res) {
  try {
    const userId = req.headers['x-user-id'];
    const user   = await User.findByPk(userId);
    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }
    return res.json({ success: true, data: safeUser(user) });
  } catch (err) {
    logger.error('Me error', { error: err.message });
    return res.status(500).json({ success: false, message: 'Failed to fetch user' });
  }
}

// ── GET /api/auth/validate ─────────────────────────────────────────
// Internal endpoint called by other services to verify tokens
async function validate(req, res) {
  try {
    const authHeader = req.headers['authorization'];
    if (!authHeader?.startsWith('Bearer ')) {
      return res.status(401).json({ valid: false });
    }
    const token   = authHeader.split(' ')[1];
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    const user    = await User.findOne({ where: { id: decoded.id, isActive: true } });
    if (!user) return res.status(401).json({ valid: false });
    return res.json({ valid: true, user: { id: user.id, email: user.email, role: user.role } });
  } catch {
    return res.status(401).json({ valid: false });
  }
}

module.exports = { register, login, refresh, logout, me, validate };
