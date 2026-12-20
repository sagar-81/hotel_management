const { z } = require('zod');

const loginSchema = z
  .object({
    identifier: z.string().trim().min(3).max(255).optional(),
    email: z.string().trim().min(3).max(255).optional(),
    phone: z.string().trim().min(7).max(30).optional(),
    password: z.string().min(1, 'Password is required'),
  })
  .refine(
    (d) => Boolean(d.identifier || d.email || d.phone),
    {
      message: 'Email or mobile number is required',
      path: ['email'],
    },
  )
  .refine(
    (d) => {
      const raw = (d.identifier || d.email || d.phone || '').trim();
      if (raw.includes('@')) {
        return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(raw);
      }
      const digits = raw.replace(/\D/g, '');
      return digits.length >= 10 && digits.length <= 15;
    },
    {
      message: 'Enter a valid email address or 10-digit mobile number',
      path: ['email'],
    },
  );

const registerCustomerSchema = z.object({
  email: z.string().trim().email('Valid email is required').toLowerCase(),
  password: z
    .string()
    .min(8, 'Password must be at least 8 characters')
    .max(128, 'Password must be at most 128 characters'),
  fullName: z.string().trim().min(2, 'Full name is required').max(150),
  phone: z.string().trim().max(30).optional(),
});

const refreshTokenSchema = z.object({
  refreshToken: z.string().min(1, 'Refresh token is required'),
});

const logoutSchema = z.object({
  refreshToken: z.string().min(1, 'Refresh token is required'),
});

const forgotPasswordSchema = z.object({
  email: z.string().trim().email('Valid email is required').toLowerCase(),
});

module.exports = {
  loginSchema,
  registerCustomerSchema,
  refreshTokenSchema,
  logoutSchema,
  forgotPasswordSchema,
};
