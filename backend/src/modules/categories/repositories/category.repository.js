const { Category } = require('../../../database/models');

class CategoryRepository {
  async findAllByHotel(hotelId) {
    return Category.findAll({
      where: { hotelId },
      order: [
        ['sortOrder', 'ASC'],
        ['name', 'ASC'],
      ],
    });
  }

  async findByIdAndHotel(id, hotelId) {
    return Category.findOne({ where: { id, hotelId } });
  }

  async create(data) {
    return Category.create(data);
  }

  async update(category, data) {
    return category.update(data);
  }

  async delete(category) {
    return category.destroy();
  }
}

const categoryRepository = new CategoryRepository();

module.exports = {
  CategoryRepository,
  categoryRepository,
};
