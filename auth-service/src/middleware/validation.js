const Joi = require('joi');

const registerSchema = Joi.object({
  email: Joi.string().email().required().messages({
    'string.email': 'Please provide a valid email address',
    'any.required': 'Email is required'
  }),
  password: Joi.string().min(8).max(100)
    .pattern(/^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)/)
    .required()
    .messages({
      'string.min': 'Password must be at least 8 characters',
      'string.pattern.base': 'Password must contain uppercase, lowercase and a number',
      'any.required': 'Password is required'
    }),
  firstName: Joi.string().min(1).max(100).optional(),
  lastName:  Joi.string().min(1).max(100).optional(),
  role: Joi.string().valid('user', 'instructor').default('user')
});

const loginSchema = Joi.object({
  email:    Joi.string().email().required(),
  password: Joi.string().required()
});

const refreshSchema = Joi.object({
  refreshToken: Joi.string().required()
});

function validate(schema) {
  return (req, res, next) => {
    const { error, value } = schema.validate(req.body, { abortEarly: false });
    if (error) {
      const details = error.details.map(d => d.message);
      return res.status(400).json({ success: false, message: 'Validation failed', errors: details });
    }
    req.body = value;
    next();
  };
}

module.exports = { registerSchema, loginSchema, refreshSchema, validate };
