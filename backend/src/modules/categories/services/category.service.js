const { NotFoundError } = require('../../../core/errors/AppError');
const { categoryRepository } = require('../repositories/category.repository');

class CategoryService {
  constructor(repo = categoryRepository) {
    this.repo = repo;
  }

  async listCategories(hotelId) {
    const categories = await this.repo.findAllByHotel(hotelId);
    if (categories.length === 0 && process.env.NODE_ENV !== 'test') {
      const defaults = [
        { name: 'Starters', description: 'Appetizers and light bites', sortOrder: 1 },
        { name: 'Main Course', description: 'Lunch, dinner & curries', sortOrder: 2 },
        { name: 'Beverages', description: 'Drinks, tea, coffee & juices', sortOrder: 3 },
      ];
      for (const item of defaults) {
        await this.repo.create({
          hotelId,
          name: item.name,
          description: item.description,
          sortOrder: item.sortOrder,
          isActive: true,
        });
      }
      return this.repo.findAllByHotel(hotelId);
    }
    return categories;
  }

  async createCategory(hotelId, input) {
    return this.repo.create({
      hotelId,
      name: input.name,
      description: input.description ?? null,
      sortOrder: input.sortOrder,
      isActive: input.isActive,
    });
  }

  async updateCategory(hotelId, categoryId, input) {
    const category = await this.repo.findByIdAndHotel(categoryId, hotelId);
    if (!category) {
      throw new NotFoundError('Category not found');
    }
    return this.repo.update(category, input);
  }

  async deleteCategory(hotelId, categoryId) {
    const category = await this.repo.findByIdAndHotel(categoryId, hotelId);
    if (!category) {
      throw new NotFoundError('Category not found');
    }
    await this.repo.delete(category);
  }
}

const categoryService = new CategoryService();

module.exports = {
  CategoryService,
  categoryService,
};
