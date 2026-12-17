const { BadRequestError, NotFoundError } = require('../../../core/errors/AppError');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { assertProductLimit } = require('../../../core/utils/planLimits');
const { getSocketIO } = require('../../../realtime/socket');
const { categoryRepository } = require('../../categories/repositories/category.repository');
const { productRepository } = require('../repositories/product.repository');

class ProductService {
  constructor(
    repo = productRepository,
    catRepo = categoryRepository,
  ) {
    this.repo = repo;
    this.catRepo = catRepo;
  }

  async listProducts(hotelId, query) {
    const { rows, count } = await this.repo.findAllByHotel(hotelId, {
      page: query.page,
      limit: query.limit,
      search: query.search,
      categoryId: query.categoryId,
      dietaryType: query.dietaryType,
      isAvailable: query.isAvailable,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async createProduct(hotelId, input) {
    await assertProductLimit(hotelId, 1);

    const category = await this.catRepo.findByIdAndHotel(
      input.categoryId,
      hotelId,
    );
    if (!category) {
      throw new BadRequestError('Category does not belong to this hotel');
    }

    const images = Array.isArray(input.images)
      ? input.images
      : input.imageUrl
        ? [input.imageUrl]
        : [];
    const primaryImage = images.length > 0 ? images[0] : (input.imageUrl ?? null);

    return this.repo.create({
      hotelId,
      categoryId: input.categoryId,
      name: input.name,
      nameLocal: input.nameLocal ?? null,
      description: input.description ?? null,
      dietaryType: input.dietaryType,
      mealCourse: input.mealCourse,
      spiceLevel: input.spiceLevel ?? null,
      price: input.price,
      imageUrl: primaryImage,
      images,
      preparationVideoUrl: input.preparationVideoUrl ?? null,
      ingredients: input.ingredients ?? [],
      showIngredients: input.showIngredients ?? true,
      showVideo: input.showVideo ?? true,
      showRatings: input.showRatings ?? true,
      isAvailable: input.isAvailable ?? true,
      isOutOfStock:
        input.stockQuantity === 0 ? true : (input.isOutOfStock ?? false),
      stockQuantity: input.stockQuantity ?? null,
      preparationTimeMins: input.preparationTimeMins ?? null,
      variants: input.variants ?? [],
      addons: input.addons ?? [],
    });
  }

  async updateProduct(hotelId, productId, input) {
    const product = await this.repo.findByIdAndHotel(productId, hotelId);
    if (!product) {
      throw new NotFoundError('Product not found');
    }

    if (input.categoryId) {
      const category = await this.catRepo.findByIdAndHotel(
        input.categoryId,
        hotelId,
      );
      if (!category) {
        throw new BadRequestError('Category does not belong to this hotel');
      }
    }

    const payload = { ...input };
    if (Array.isArray(payload.images)) {
      payload.imageUrl =
        payload.images.length > 0 ? payload.images[0] : (payload.imageUrl ?? null);
    }
    if (payload.stockQuantity !== undefined) {
      if (payload.stockQuantity === null) {
        payload.isOutOfStock = false;
      } else {
        payload.isOutOfStock = payload.stockQuantity <= 0;
      }
    }

    const updated = await this.repo.update(product, payload);

    const io = getSocketIO();
    if (io) {
      const stockEvent = {
        productId: updated.id,
        hotelId,
        stockQuantity: updated.stockQuantity ?? null,
        isOutOfStock: Boolean(updated.isOutOfStock),
        isAvailable: Boolean(updated.isAvailable),
      };
      io.to(`hotel:${hotelId}`).emit('product:stock_updated', stockEvent);
      io.to(`hotel:${hotelId}:public`).emit('product:stock_updated', stockEvent);
      io.to('admin:global').emit('product:stock_updated', stockEvent);
    }

    return updated;
  }

  async deleteProduct(hotelId, productId) {
    const product = await this.repo.findByIdAndHotel(productId, hotelId);
    if (!product) {
      throw new NotFoundError('Product not found');
    }
    await this.repo.delete(product);
  }
}

const productService = new ProductService();

module.exports = {
  ProductService,
  productService,
};
