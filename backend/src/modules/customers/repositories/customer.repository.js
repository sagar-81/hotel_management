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

  async findPublicMenuByHotel(hotelId) {
    const [categories, products] = await Promise.all([
      Category.findAll({
        where: { hotelId, isActive: true },
        order: [
          ['sortOrder', 'ASC'],
          ['name', 'ASC'],
        ],
      }),
      Product.findAll({
        where: { hotelId, isAvailable: true },
        order: [['name', 'ASC']],
      }),
    ]);

    return { categories, products };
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
