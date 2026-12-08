const request = require('supertest');
const { createApp } = require('../../src/app');
const {
  DietaryType,
  OrderStatus,
  SpiceLevel,
  UserRole,
} = require('../../src/core/constants/roles');
const { BadRequestError, ConflictError } = require('../../src/core/errors/AppError');
const { signAccessToken } = require('../../src/core/utils/jwt');
const { sequelize } = require('../../src/database/models');
const {
  CustomerService,
  toPublicProductDto,
} = require('../../src/modules/customers/services/customer.service');

const HOTEL_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const CATEGORY_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const PRODUCT_ID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const ORDER_ID = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';

const vendorToken = signAccessToken({
  sub: '22222222-2222-4222-8222-222222222222',
  email: 'vendor@hotelflow.local',
  role: UserRole.HOTEL_VENDOR,
  hotelId: HOTEL_ID,
});

describe('Rich Product Details, Portions & Post-Order Ratings', () => {
  const app = createApp();

  it('requires dietaryType (VEG/NON_VEG/EGG/VEGAN) when creating a product', async () => {
    const res = await request(app)
      .post('/api/v1/vendor/products')
      .set('Authorization', `Bearer ${vendorToken}`)
      .send({
        categoryId: CATEGORY_ID,
        name: 'Pav Bhaji',
        price: '120.00',
        // missing dietaryType
      });

    expect(res.status).toBe(422);
    expect(res.body.success).toBe(false);
  });

  it('hides ingredients, preparation video, and ratings from public menu when vendor disables visibility', () => {
    const baseProduct = {
      id: PRODUCT_ID,
      categoryId: CATEGORY_ID,
      name: 'Special Jeera Rice',
      description: 'Fragrant basmati rice',
      dietaryType: DietaryType.VEG,
      spiceLevel: SpiceLevel.MILD,
      price: '140.00',
      preparationVideoUrl: 'https://cdn.example.com/rice-making.mp4',
      ingredients: ['Basmati Rice', 'Cumin', 'Ghee'],
      variants: [
        { name: 'Half', priceDelta: '0.00', isDefault: true },
        { name: 'Full', priceDelta: '80.00', isDefault: false },
      ],
      addons: [{ name: 'Extra Raita', price: '30.00' }],
      averageRating: '4.75',
      ratingCount: 12,
      isAvailable: true,
      isOutOfStock: false,
    };

    const hiddenView = toPublicProductDto({
      ...baseProduct,
      showIngredients: false,
      showVideo: false,
      showRatings: false,
    });

    expect(hiddenView.ingredients).toEqual([]);
    expect(hiddenView.preparationVideoUrl).toBeNull();
    expect(hiddenView.averageRating).toBeNull();
    expect(hiddenView.ratingCount).toBeNull();
    expect(hiddenView.variants).toHaveLength(2);

    const visibleView = toPublicProductDto({
      ...baseProduct,
      showIngredients: true,
      showVideo: true,
      showRatings: true,
    });

    expect(visibleView.ingredients).toEqual(['Basmati Rice', 'Cumin', 'Ghee']);
    expect(visibleView.preparationVideoUrl).toBe('https://cdn.example.com/rice-making.mp4');
    expect(visibleView.averageRating).toBe('4.75');
    expect(visibleView.ratingCount).toBe(12);
  });

  it('allows rating only after order is served/paid and prevents duplicate ratings', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));

    const pendingOrderRepo = {
      findOrderById: vi.fn().mockResolvedValue({
        id: ORDER_ID,
        hotelId: HOTEL_ID,
        customerId: 'cust-1',
        status: OrderStatus.PENDING,
      }),
    };

    const pendingService = new CustomerService(pendingOrderRepo);
    await expect(
      pendingService.rateOrderProduct(
        ORDER_ID,
        { productId: PRODUCT_ID, rating: 5 },
        { id: 'cust-1', role: UserRole.CUSTOMER },
      ),
    ).rejects.toThrow(BadRequestError);

    const paidRepo = {
      findOrderById: vi.fn().mockResolvedValue({
        id: ORDER_ID,
        hotelId: HOTEL_ID,
        customerId: 'cust-1',
        status: OrderStatus.PAID,
      }),
      findOrderItem: vi.fn().mockResolvedValue({ id: 'oi-1' }),
      findExistingRating: vi
        .fn()
        .mockResolvedValueOnce(null)
        .mockResolvedValueOnce({ id: 'existing-rating' }),
      createRating: vi.fn().mockImplementation(async (data) => ({
        id: 'rating-1',
        ...data,
      })),
      recomputeProductRatingStats: vi.fn().mockResolvedValue({
        ratingCount: 1,
        averageRating: '5.00',
      }),
    };

    const service = new CustomerService(paidRepo);
    const created = await service.rateOrderProduct(
      ORDER_ID,
      { productId: PRODUCT_ID, rating: 5, review: 'Delicious Pav Bhaji!' },
      { id: 'cust-1', role: UserRole.CUSTOMER },
    );

    expect(created.rating.rating).toBe(5);
    expect(created.productStats.averageRating).toBe('5.00');

    await expect(
      service.rateOrderProduct(
        ORDER_ID,
        { productId: PRODUCT_ID, rating: 4 },
        { id: 'cust-1', role: UserRole.CUSTOMER },
      ),
    ).rejects.toThrow(ConflictError);
  });

  it('returns ratingsHidden: true when vendor hides product ratings', async () => {
    const mockRepo = {
      findPublicProductById: vi.fn().mockResolvedValue({
        id: PRODUCT_ID,
        showRatings: false,
        averageRating: '4.50',
        ratingCount: 10,
      }),
      findVisibleRatingsForProduct: vi.fn(),
    };

    const service = new CustomerService(mockRepo);
    const result = await service.getPublicProductRatings(PRODUCT_ID);

    expect(result.ratingsHidden).toBe(true);
    expect(result.averageRating).toBeNull();
    expect(result.items).toEqual([]);
    expect(mockRepo.findVisibleRatingsForProduct).not.toHaveBeenCalled();
  });
});
