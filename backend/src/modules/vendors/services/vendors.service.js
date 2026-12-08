const { hotelsService } = require('../../hotels/services/hotels.service');
const { orderRepository } = require('../../orders/repositories/order.repository');

class VendorsService {
  async getDashboard(hotelId) {
    const [hotel, orderStats] = await Promise.all([
      hotelsService.getHotelById(hotelId),
      orderRepository.getDashboardStatsByHotel(hotelId),
    ]);
    return { hotel, orderStats };
  }

  async getHotelProfile(hotelId) {
    return hotelsService.getHotelById(hotelId);
  }

  async updateHotelProfile(hotelId, input) {
    return hotelsService.updateHotel(hotelId, input);
  }
}

const vendorsService = new VendorsService();

module.exports = {
  VendorsService,
  vendorsService,
};
