const { Op } = require('sequelize');
const { Category, Product } = require('../../../database/models');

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

    return Product.findAndCountAll({
      where,
      include: [
        {
          model: Category,
          as: 'category',
          attributes: ['id', 'name'],
        },
      ],
      limit: options.limit,
      offset: (options.page - 1) * options.limit,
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
