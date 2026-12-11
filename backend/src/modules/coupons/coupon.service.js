const {
  BadRequestError,
  ConflictError,
  NotFoundError,
} = require('../../core/errors/AppError');
const { Coupon } = require('../../database/models');

class CouponService {
  async listByHotel(hotelId) {
    return Coupon.findAll({
      where: { hotelId },
      order: [['createdAt', 'DESC']],
    });
  }

  async create(hotelId, input) {
    const code = String(input.code || '')
      .trim()
      .toUpperCase();
    if (!code || code.length < 2) {
      throw new BadRequestError('Coupon code must be at least 2 characters.');
    }

    const existing = await Coupon.findOne({ where: { hotelId, code } });
    if (existing) {
      throw new ConflictError(`Coupon "${code}" already exists.`);
    }

    const discountValue = Number(input.discountValue || 0);
    if (!Number.isFinite(discountValue) || discountValue <= 0) {
      throw new BadRequestError('Discount value must be greater than 0.');
    }
    if (input.discountType === 'PERCENTAGE' && discountValue > 100) {
      throw new BadRequestError('Percentage discount cannot exceed 100%.');
    }

    return Coupon.create({
      hotelId,
      code,
      description: input.description?.trim() || null,
      discountType: input.discountType === 'FIXED' ? 'FIXED' : 'PERCENTAGE',
      discountValue: discountValue.toFixed(2),
      minOrderAmount: Number(input.minOrderAmount || 0).toFixed(2),
      maxDiscountAmount:
        input.maxDiscountAmount !== undefined &&
        input.maxDiscountAmount !== null &&
        String(input.maxDiscountAmount).trim() !== ''
          ? Number(input.maxDiscountAmount).toFixed(2)
          : null,
      isActive: input.isActive !== false,
      expiresAt: input.expiresAt ? new Date(input.expiresAt) : null,
    });
  }

  async update(hotelId, couponId, input) {
    const coupon = await Coupon.findOne({ where: { id: couponId, hotelId } });
    if (!coupon) {
      throw new NotFoundError('Coupon not found.');
    }

    const next = {};
    if (input.code !== undefined) {
      const code = String(input.code).trim().toUpperCase();
      if (code.length < 2) {
        throw new BadRequestError('Coupon code must be at least 2 characters.');
      }
      if (code !== coupon.code) {
        const dup = await Coupon.findOne({ where: { hotelId, code } });
        if (dup) throw new ConflictError(`Coupon "${code}" already exists.`);
      }
      next.code = code;
    }
    if (input.description !== undefined) {
      next.description = input.description?.trim() || null;
    }
    if (input.discountType !== undefined) {
      next.discountType =
        input.discountType === 'FIXED' ? 'FIXED' : 'PERCENTAGE';
    }
    if (input.discountValue !== undefined) {
      const val = Number(input.discountValue);
      if (!Number.isFinite(val) || val <= 0) {
        throw new BadRequestError('Discount value must be greater than 0.');
      }
      next.discountValue = val.toFixed(2);
    }
    if (input.minOrderAmount !== undefined) {
      next.minOrderAmount = Number(input.minOrderAmount || 0).toFixed(2);
    }
    if (input.maxDiscountAmount !== undefined) {
      next.maxDiscountAmount =
        input.maxDiscountAmount !== null &&
        String(input.maxDiscountAmount).trim() !== ''
          ? Number(input.maxDiscountAmount).toFixed(2)
          : null;
    }
    if (input.isActive !== undefined) {
      next.isActive = Boolean(input.isActive);
    }
    if (input.expiresAt !== undefined) {
      next.expiresAt = input.expiresAt ? new Date(input.expiresAt) : null;
    }

    return coupon.update(next);
  }

  async remove(hotelId, couponId) {
    const coupon = await Coupon.findOne({ where: { id: couponId, hotelId } });
    if (!coupon) {
      throw new NotFoundError('Coupon not found.');
    }
    await coupon.destroy();
    return { id: couponId, deleted: true };
  }

  async validateAndComputeDiscount(hotelId, rawCode, subtotalCents, transaction) {
    const code = String(rawCode || '')
      .trim()
      .toUpperCase();
    if (!code) {
      throw new BadRequestError('Coupon code is required.');
    }

    const coupon = await Coupon.findOne({
      where: { hotelId, code },
      transaction,
    });
    if (!coupon || !coupon.isActive) {
      throw new BadRequestError(`Coupon "${code}" is invalid or inactive.`);
    }
    if (coupon.expiresAt && new Date(coupon.expiresAt) < new Date()) {
      throw new BadRequestError(`Coupon "${code}" has expired.`);
    }

    const minOrderCents = Math.round(Number(coupon.minOrderAmount || 0) * 100);
    if (subtotalCents < minOrderCents) {
      throw new BadRequestError(
        `Minimum order of ₹${Number(coupon.minOrderAmount).toFixed(2)} required for "${code}".`,
      );
    }

    let discountCents;
    if (coupon.discountType === 'FIXED') {
      discountCents = Math.round(Number(coupon.discountValue || 0) * 100);
    } else {
      const pct = Number(coupon.discountValue || 0);
      discountCents = Math.round((subtotalCents * pct) / 100);
      if (coupon.maxDiscountAmount !== null) {
        const maxCents = Math.round(Number(coupon.maxDiscountAmount) * 100);
        if (discountCents > maxCents) {
          discountCents = maxCents;
        }
      }
    }

    discountCents = Math.min(discountCents, subtotalCents);
    return { coupon, discountCents };
  }
}

const couponService = new CouponService();

module.exports = { CouponService, couponService };
