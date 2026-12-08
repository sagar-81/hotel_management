const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { productService } = require('../services/product.service');

class ProductController {
  async list(req, res, next) {
    try {
      const result = await productService.listProducts(req.tenantId, req.query);
      sendSuccess(
        res,
        result.items,
        'Products retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async create(req, res, next) {
    try {
      const created = await productService.createProduct(req.tenantId, req.body);
      sendCreated(res, created, 'Product created successfully');
    } catch (error) {
      next(error);
    }
  }

  async update(req, res, next) {
    try {
      const updated = await productService.updateProduct(
        req.tenantId,
        String(req.params.id),
        req.body,
      );
      sendSuccess(res, updated, 'Product updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async remove(req, res, next) {
    try {
      await productService.deleteProduct(req.tenantId, String(req.params.id));
      sendSuccess(res, null, 'Product deleted successfully');
    } catch (error) {
      next(error);
    }
  }
}

const productController = new ProductController();

module.exports = {
  ProductController,
  productController,
};
