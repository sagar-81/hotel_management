const { NotFoundError } = require('../../../core/errors/AppError');
const { categoryRepository } = require('../repositories/category.repository');

class CategoryService {
  constructor(repo = categoryRepository) {
    this.repo = repo;
  }

  async listCategories(hotelId) {
    return this.repo.findAllByHotel(hotelId);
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
