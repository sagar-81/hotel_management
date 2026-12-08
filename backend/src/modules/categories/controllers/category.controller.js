const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { categoryService } = require('../services/category.service');

class CategoryController {
  async list(req, res, next) {
    try {
      const items = await categoryService.listCategories(req.tenantId);
      sendSuccess(res, items, 'Categories retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async create(req, res, next) {
    try {
      const created = await categoryService.createCategory(req.tenantId, req.body);
      sendCreated(res, created, 'Category created successfully');
    } catch (error) {
      next(error);
    }
  }

  async update(req, res, next) {
    try {
      const updated = await categoryService.updateCategory(
        req.tenantId,
        String(req.params.id),
        req.body,
      );
      sendSuccess(res, updated, 'Category updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async remove(req, res, next) {
    try {
      await categoryService.deleteCategory(req.tenantId, String(req.params.id));
      sendSuccess(res, null, 'Category deleted successfully');
    } catch (error) {
      next(error);
    }
  }
}

const categoryController = new CategoryController();

module.exports = {
  CategoryController,
  categoryController,
};
