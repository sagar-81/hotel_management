const { Op, col, fn } = require('sequelize');
const { HotelStatus } = require('../../../core/constants/roles');
const {
  Category,
  DiningTable,
  Hotel,
  Order,
  OrderItem,
  Product,
  ProductRating,
  QrCode,
  Waiter,
} = require('../../../database/models');
const { normalizePagination } = require('../../../core/utils/pagination');

class CustomerRepository {
  async findActiveQrByToken(publicToken) {
    return QrCode.findOne({
      where: { publicToken, isActive: true },
      include: [
        {
          model: DiningTable,
          as: 'table',
          where: { isActive: true },
        },
        {
          model: Hotel,
          as: 'hotel',
          where: {
            status: HotelStatus.ACTIVE,
            archivedAt: { [Op.is]: null },
          },
        },
      ],
    });
  }

  async findActiveHotelBySlug(slug) {
    return Hotel.findOne({
      where: {
        slug,
        status: HotelStatus.ACTIVE,
        archivedAt: { [Op.is]: null },
      },
    });
  }

  async findPublicMenuByHotel(hotelId, options = {}) {
    const hasPagination =
      options.limit !== undefined && options.limit !== null;
    const limit = hasPagination
      ? Math.min(100, Math.max(1, Number(options.limit) || 12))
      : null;
    const page = Math.max(1, Number(options.page) || 1);
    const offset = limit ? (page - 1) * limit : 0;

    const [categories, productResult] = await Promise.all([
      Category.findAll({
        where: { hotelId, isActive: true },
        order: [
          ['sortOrder', 'ASC'],
          ['name', 'ASC'],
        ],
      }),
      limit
        ? Product.findAndCountAll({
            where: { hotelId, isAvailable: true },
            order: [['name', 'ASC']],
            limit,
            offset,
          })
        : Product.findAll({
            where: { hotelId, isAvailable: true },
            order: [['name', 'ASC']],
          }),
    ]);

    if (limit) {
      const products = productResult.rows;
      const total = Number(productResult.count || 0);
      return {
        categories,
        products,
        pagination: {
          page,
          limit,
          total,
          hasMore: offset + products.length < total,
        },
      };
    }

    return {
      categories,
      products: productResult,
      pagination: {
        page: 1,
        limit: productResult.length,
        total: productResult.length,
        hasMore: false,
      },
    };
  }

  async searchPublicProductsByHotel(
    hotelId,
    { q = '', categoryId = '', dietary = '', sort = '', page = 1, limit = 12 } = {},
  ) {
    const where = { hotelId, isAvailable: true };
    if (categoryId && categoryId.toUpperCase() !== 'ALL') {
      where.categoryId = categoryId;
    }

    const diet = dietary.trim().toUpperCase();
    if (diet === 'VEG') {
      where.dietaryType = { [Op.in]: ['VEG', 'VEGAN'] };
    } else if (diet === 'NON_VEG') {
      where.dietaryType = { [Op.in]: ['NON_VEG', 'EGG'] };
    } else if (diet && diet !== 'ALL') {
      where.dietaryType = diet;
    }

    const search = q.trim();
    if (search) {
      where[Op.or] = [
        { name: { [Op.like]: `%${search}%` } },
        { description: { [Op.like]: `%${search}%` } },
      ];
    }

    let order = [['name', 'ASC']];
    if (sort === 'price_asc') {
      order = [['price', 'ASC'], ['name', 'ASC']];
    } else if (sort === 'price_desc') {
      order = [['price', 'DESC'], ['name', 'ASC']];
    } else if (sort === 'rating_desc') {
      order = [
        ['averageRating', 'DESC'],
        ['ratingCount', 'DESC'],
        ['name', 'ASC'],
      ];
    }

    const safeLimit = Math.min(100, Math.max(1, Number(limit) || 12));
    const safePage = Math.max(1, Number(page) || 1);
    const offset = (safePage - 1) * safeLimit;

    const { rows, count } = await Product.findAndCountAll({
      where,
      order,
      limit: safeLimit,
      offset,
    });
    const total = Number(count || 0);
    return {
      products: rows,
      pagination: {
        page: safePage,
        limit: safeLimit,
        total,
        hasMore: offset + rows.length < total,
      },
    };
  }

  async findRatingsForOrder(orderId) {
    return ProductRating.findAll({
      where: { orderId },
      attributes: ['productId', 'rating', 'review'],
      raw: true,
    });
  }

  async findProductsForOrder(hotelId, productIds, transaction) {
    return Product.findAll({
      where: {
        id: { [Op.in]: productIds },
        hotelId,
        isAvailable: true,
        isOutOfStock: false,
      },
      transaction,
    });
  }

  async createOrderWithItems(orderData, itemsData, transaction) {
    const order = await Order.create(orderData, { transaction });
    const items = await OrderItem.bulkCreate(
      itemsData.map((item) => ({
        ...item,
        orderId: order.id,
      })),
      { transaction },
    );

    return { order, items };
  }

  async findOrderById(id) {
    return Order.findByPk(id, {
      include: [
        { model: OrderItem, as: 'items' },
        { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
        { model: Hotel, as: 'hotel', attributes: ['id', 'name', 'slug', 'currency'] },
        { model: Waiter, as: 'waiter', attributes: ['id', 'name', 'phone', 'photoUrl'] },
      ],
    });
  }

  async findOrderItem(orderId, productId, transaction) {
    return OrderItem.findOne({
      where: { orderId, productId },
      transaction,
    });
  }

  async findExistingRating(orderId, productId, transaction) {
    return ProductRating.findOne({
      where: { orderId, productId },
      transaction,
    });
  }

  async createRating(data, transaction) {
    return ProductRating.create(data, { transaction });
  }

  async recomputeProductRatingStats(productId, transaction) {
    const stats = await ProductRating.findOne({
      attributes: [
        [fn('COUNT', col('id')), 'ratingCount'],
        [fn('AVG', col('rating')), 'averageRating'],
      ],
      where: { productId, isVisible: true },
      raw: true,
      transaction,
    });

    const ratingCount = Number(stats?.ratingCount || 0);
    const averageRating = ratingCount > 0
      ? Number(stats.averageRating).toFixed(2)
      : '0.00';

    await Product.update(
      { ratingCount, averageRating },
      { where: { id: productId }, transaction },
    );

    return { ratingCount, averageRating };
  }

  async findPublicProductById(productId) {
    return Product.findByPk(productId);
  }

  async findVisibleRatingsForProduct(productId) {
    return ProductRating.findAll({
      where: { productId, isVisible: true },
      order: [['createdAt', 'DESC']],
      limit: 50,
    });
  }

  async findCustomerOrderHistory(customerId, normalizedPhone, options) {
    const orConditions = [{ customerId }];
    if (normalizedPhone) {
      orConditions.push({ customerPhone: normalizedPhone });
    }

    const { limit, offset } = normalizePagination(options);

    return Order.findAndCountAll({
      where: { [Op.or]: orConditions },
      include: [
        { model: OrderItem, as: 'items' },
        { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
        { model: Hotel, as: 'hotel', attributes: ['id', 'name', 'slug', 'currency'] },
        { model: Waiter, as: 'waiter', attributes: ['id', 'name', 'phone', 'photoUrl'] },
      ],
      limit,
      offset,
      order: [['createdAt', 'DESC']],
    });
  }
}

const customerRepository = new CustomerRepository();

module.exports = {
  CustomerRepository,
  customerRepository,
};
