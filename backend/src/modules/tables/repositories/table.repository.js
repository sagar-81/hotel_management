const { col, fn, Op } = require('sequelize');
const { OrderStatus } = require('../../../core/constants/roles');
const { DiningTable, Order, QrCode, Waiter } = require('../../../database/models');

class TableRepository {
  async findAllByHotel(hotelId) {
    return DiningTable.findAll({
      where: { hotelId },
      include: [
        {
          model: QrCode,
          as: 'qrCodes',
          where: { isActive: true },
          required: false,
        },
        {
          model: Waiter,
          as: 'defaultWaiter',
          attributes: ['id', 'name', 'phone', 'photoUrl'],
          required: false,
        },
      ],
      order: [['tableNumber', 'ASC']],
    });
  }

  async findByIdAndHotel(id, hotelId) {
    return DiningTable.findOne({ where: { id, hotelId } });
  }

  async findByNumberAndHotel(tableNumber, hotelId) {
    return DiningTable.findOne({ where: { tableNumber, hotelId } });
  }

  async create(data) {
    return DiningTable.create(data);
  }

  async update(table, data) {
    return table.update(data);
  }

  async deactivateTableQrCodes(tableId, transaction) {
    await QrCode.update(
      { isActive: false },
      { where: { tableId, isActive: true }, transaction },
    );
  }

  async createQrCode(data, transaction) {
    return QrCode.create(data, { transaction });
  }

  async findLatestQrByTable(tableId, hotelId) {
    return QrCode.findOne({
      where: { tableId, hotelId, isActive: true },
      order: [['createdAt', 'DESC']],
    });
  }

  async bulkCreateTables(tablesData, transaction) {
    return DiningTable.bulkCreate(tablesData, { transaction });
  }

  async getTableWiseOrderAggregates(hotelId, from, to) {
    const where = { hotelId };
    if (from && to) {
      where.createdAt = { [Op.between]: [from, to] };
    }

    return Order.findAll({
      attributes: [
        'tableId',
        [fn('COUNT', col('id')), 'totalOrders'],
        [
          fn(
            'SUM',
            col('total_amount'),
          ),
          'grossAmount',
        ],
        [
          fn(
            'SUM',
            fn('IF', { [Op.eq]: [col('status'), OrderStatus.PAID] }, col('total_amount'), 0),
          ),
          'paidEarnings',
        ],
      ],
      where,
      group: ['tableId'],
      raw: true,
    });
  }

  async findOrdersForAnalytics(hotelId, from, to) {
    const where = { hotelId };
    if (from && to) {
      where.createdAt = { [Op.between]: [from, to] };
    }
    return Order.findAll({
      where,
      attributes: ['id', 'tableId', 'status', 'totalAmount', 'createdAt'],
      raw: true,
    });
  }
}

const tableRepository = new TableRepository();

module.exports = {
  TableRepository,
  tableRepository,
};
