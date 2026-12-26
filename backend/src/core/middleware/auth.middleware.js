const { UserRole } = require('../constants/roles');
const { ForbiddenError, UnauthorizedError } = require('../errors/AppError');
const { verifyAccessToken } = require('../utils/jwt');

function authenticate(req, _res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    next(new UnauthorizedError('Missing or invalid Authorization header'));
    return;
  }

  const token = authHeader.slice(7).trim();
  if (!token) {
    next(new UnauthorizedError('Access token is required'));
    return;
  }

  try {
    const payload = verifyAccessToken(token);
    req.user = {
      id: payload.sub,
      email: payload.email,
      role: payload.role,
      hotelId: payload.hotelId ?? null,
    };
    req.tenantId = payload.hotelId ?? null;
    next();
  } catch (error) {
    next(error);
  }
}

function authorizeRoles(...allowedRoles) {
  return (req, _res, next) => {
    if (!req.user) {
      next(new UnauthorizedError('Authentication required'));
      return;
    }

    if (!allowedRoles.includes(req.user.role)) {
      next(
        new ForbiddenError(
          'You do not have permission to access this resource',
        ),
      );
      return;
    }

    next();
  };
}

/**
 * Enforces hotel-level tenant isolation:
 * - ADMIN can access all hotels (and optionally scope via param/header).
 * - HOTEL_VENDOR must belong to a hotel and cannot access another hotel's resources.
 */
function requireTenantAccess(options = {}) {
  const { paramKey = 'hotelId' } = options;

  return (req, _res, next) => {
    if (!req.user) {
      next(new UnauthorizedError('Authentication required'));
      return;
    }

    const requestedHotelId =
      req.params[paramKey] ||
      (typeof req.body?.hotelId === 'string' ? req.body.hotelId : undefined) ||
      req.header('X-Hotel-Id');

    if (req.user.role === UserRole.ADMIN) {
      req.tenantId = requestedHotelId ?? null;
      next();
      return;
    }

    const staffOrVendorRoles = [
      UserRole.HOTEL_VENDOR,
      UserRole.WAITER,
      UserRole.KITCHEN_STAFF,
    ];
    if (staffOrVendorRoles.includes(req.user.role)) {
      if (!req.user.hotelId) {
        next(
          new ForbiddenError('Hotel account is not associated with any hotel'),
        );
        return;
      }

      if (requestedHotelId && requestedHotelId !== req.user.hotelId) {
        next(
          new ForbiddenError(
            'Cross-tenant access denied: cannot access another hotel',
          ),
        );
        return;
      }

      req.tenantId = req.user.hotelId;
      next();
      return;
    }

    next(new ForbiddenError('Tenant access denied for this role'));
  };
}

function optionalAuthenticate(req, _res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    next();
    return;
  }

  const token = authHeader.slice(7).trim();
  if (!token) {
    next();
    return;
  }

  try {
    const payload = verifyAccessToken(token);
    req.user = {
      id: payload.sub,
      email: payload.email,
      role: payload.role,
      hotelId: payload.hotelId ?? null,
    };
    req.tenantId = payload.hotelId ?? null;
    next();
  } catch {
    // Allow guest-capable routes to proceed even if the client sent a stale/expired token
    req.user = undefined;
    req.tenantId = null;
    next();
  }
}

function requireVendorPermission(moduleKey, action = 'view') {
  return async (req, _res, next) => {
    try {
      if (!req.user) {
        next(new UnauthorizedError('Authentication required'));
        return;
      }
      if (req.user.role !== UserRole.HOTEL_VENDOR) {
        next();
        return;
      }
      const { HotelUser } = require('../../database/models');
      const membership = await HotelUser.findOne({
        where: {
          hotelId: req.tenantId,
          userId: req.user.id,
          isActive: true,
        },
        attributes: ['isPrimaryOwner', 'permissions'],
      });
      if (!membership) {
        next(new ForbiddenError('Hotel membership not found or inactive'));
        return;
      }
      if (membership.isPrimaryOwner || !membership.permissions) {
        next();
        return;
      }
      const modulePerms = membership.permissions[moduleKey];
      const allowed = Boolean(modulePerms && modulePerms[action] === true);
      if (!allowed) {
        next(
          new ForbiddenError(
            `You do not have "${action}" permission for ${moduleKey}.`,
          ),
        );
        return;
      }
      next();
    } catch (err) {
      next(err);
    }
  };
}

module.exports = {
  authenticate,
  optionalAuthenticate,
  authorizeRoles,
  requireTenantAccess,
  requireVendorPermission,
};
