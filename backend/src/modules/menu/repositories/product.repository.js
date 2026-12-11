const { Op } = require('sequelize');
const { Category, Product } = require('../../../database/models');
const { normalizePagination } = require('../../../core/utils/pagination');

class ProductRepository {
  async findAllByHotel(hotelId, options) {
    const where = { hotelId };

    if (options.categoryId) {
      where.categoryId = options.categoryId;
    }

    if (options.dietaryType) {
      where.dietaryType = options.dietaryType;
    }

    if (typeof options.isAvailable === 'boolean') {
      where.isAvailable = options.isAvailable;
    }

    if (options.search) {
      where.name = { [Op.like]: `%${options.search}%` };
    }

    const { limit, offset } = normalizePagination(options);

    return Product.findAndCountAll({
      where,
      include: [
        {
          model: Category,
          as: 'category',
          attributes: ['id', 'name'],
        },
      ],
      limit,
      offset,
      order: [['createdAt', 'DESC']],
    });
  }

  async findByIdAndHotel(id, hotelId) {
    return Product.findOne({ where: { id, hotelId } });
  }

  async create(data) {
    return Product.create(data);
  }

  async update(product, data) {
    return product.update(data);
  }

  async delete(product) {
    return product.destroy();
  }
}

const productRepository = new ProductRepository();

module.exports = {
  ProductRepository,
  productRepository,
};
