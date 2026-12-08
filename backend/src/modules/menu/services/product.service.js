const { BadRequestError, NotFoundError } = require('../../../core/errors/AppError');
const { buildPaginationMeta } = require('../../../core/utils/response');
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
    const category = await this.catRepo.findByIdAndHotel(
      input.categoryId,
      hotelId,
    );
    if (!category) {
      throw new BadRequestError('Category does not belong to this hotel');
    }

    return this.repo.create({
      hotelId,
      categoryId: input.categoryId,
      name: input.name,
      description: input.description ?? null,
      dietaryType: input.dietaryType,
      spiceLevel: input.spiceLevel ?? null,
      price: input.price,
      imageUrl: input.imageUrl ?? null,
      preparationVideoUrl: input.preparationVideoUrl ?? null,
      ingredients: input.ingredients ?? [],
      showIngredients: input.showIngredients ?? true,
      showVideo: input.showVideo ?? true,
      showRatings: input.showRatings ?? true,
      isAvailable: input.isAvailable ?? true,
      isOutOfStock: input.isOutOfStock ?? false,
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

    return this.repo.update(product, input);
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
