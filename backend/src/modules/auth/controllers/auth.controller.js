const { UserRole } = require('../../../core/constants/roles');
const { UnauthorizedError } = require('../../../core/errors/AppError');
const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { authService } = require('../services/auth.service');

function extractMetadata(req) {
  return {
    userAgent: req.get('user-agent'),
    ipAddress: req.ip,
  };
}

class AuthController {
  async adminLogin(req, res, next) {
    try {
      const result = await authService.loginWithRole(
        req.body,
        UserRole.ADMIN,
        extractMetadata(req),
      );
      sendSuccess(res, result, 'Admin login successful');
    } catch (error) {
      next(error);
    }
  }

  async vendorLogin(req, res, next) {
    try {
      const result = await authService.loginWithRole(
        req.body,
        UserRole.HOTEL_VENDOR,
        extractMetadata(req),
      );
      sendSuccess(res, result, 'Vendor login successful');
    } catch (error) {
      next(error);
    }
  }

  async customerLogin(req, res, next) {
    try {
      const result = await authService.loginWithRole(
        req.body,
        UserRole.CUSTOMER,
        extractMetadata(req),
      );
      sendSuccess(res, result, 'Customer login successful');
    } catch (error) {
      next(error);
    }
  }

  async registerCustomer(req, res, next) {
    try {
      const result = await authService.registerCustomer(
        req.body,
        extractMetadata(req),
      );
      sendCreated(res, result, 'Customer registration successful');
    } catch (error) {
      next(error);
    }
  }

  async refresh(req, res, next) {
    try {
      const { refreshToken } = req.body;
      const result = await authService.refreshSession(
        refreshToken,
        extractMetadata(req),
      );
      sendSuccess(res, result, 'Session refreshed successfully');
    } catch (error) {
      next(error);
    }
  }

  async logout(req, res, next) {
    try {
      const { refreshToken } = req.body;
      await authService.logout(refreshToken);
      sendSuccess(res, null, 'Logged out successfully');
    } catch (error) {
      next(error);
    }
  }

  async me(req, res, next) {
    try {
      if (!req.user) {
        throw new UnauthorizedError('Authentication required');
      }
      const user = await authService.getCurrentUser(req.user.id);
      sendSuccess(res, user, 'Authenticated user profile retrieved');
    } catch (error) {
      next(error);
    }
  }

  async forgotPassword(req, res, next) {
    try {
      const { email } = req.body;
      const result = await authService.forgotPassword(email);
      sendSuccess(
        res,
        result,
        'If an account exists for this email, password reset instructions have been queued',
      );
    } catch (error) {
      next(error);
    }
  }
}

const authController = new AuthController();

module.exports = {
  AuthController,
  authController,
};
