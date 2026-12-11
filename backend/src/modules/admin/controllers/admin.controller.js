const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { auditLogsService } = require('../../audit-logs/services/audit-logs.service');
const { hotelsService } = require('../../hotels/services/hotels.service');
const { orderService } = require('../../orders/services/order.service');
const { orderRepository } = require('../../orders/repositories/order.repository');
const { tableService } = require('../../tables/services/table.service');
const { adminService } = require('../services/admin.service');

function buildAuditMeta(req) {
  return {
    adminUserId: req.user?.id,
    ipAddress: req.ip,
    requestId: req.requestId,
  };
}

class AdminController {
  async getDashboard(req, res, next) {
    try {
      const summary = await adminService.getDashboardSummary(req.query);
      sendSuccess(res, summary, 'Admin dashboard retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async listHotels(req, res, next) {
    try {
      const result = await hotelsService.listHotels(req.query);
      sendSuccess(
        res,
        result.items,
        'Hotels retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async createHotel(req, res, next) {
    try {
      const hotel = await hotelsService.createHotel(req.body, req.user?.id);
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'HOTEL_REGISTERED',
        targetType: 'HOTEL',
        targetId: hotel.id,
        newValue: hotel,
      });
      sendCreated(res, hotel, 'Hotel created successfully');
    } catch (error) {
      next(error);
    }
  }

  async getHotel(req, res, next) {
    try {
      const hotel = await hotelsService.getHotelById(String(req.params.id));
      sendSuccess(res, hotel, 'Hotel retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateHotel(req, res, next) {
    try {
      const hotel = await hotelsService.updateHotel(
        String(req.params.id),
        req.body,
      );
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'HOTEL_UPDATED',
        targetType: 'HOTEL',
        targetId: hotel.id,
        newValue: req.body,
      });
      sendSuccess(res, hotel, 'Hotel updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateHotelStatus(req, res, next) {
    try {
      const { status } = req.body;
      const hotel = await hotelsService.updateHotelStatus(
        String(req.params.id),
        status,
      );
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'HOTEL_STATUS_CHANGED',
        targetType: 'HOTEL',
        targetId: hotel.id,
        newValue: { status },
      });
      sendSuccess(res, hotel, 'Hotel status updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async archiveHotel(req, res, next) {
    try {
      const hotel = await hotelsService.archiveHotel(String(req.params.id));
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'HOTEL_ARCHIVED',
        targetType: 'HOTEL',
        targetId: hotel.id,
      });
      sendSuccess(res, hotel, 'Hotel archived successfully');
    } catch (error) {
      next(error);
    }
  }

  async resetVendorPassword(req, res, next) {
    try {
      const result = await hotelsService.resetVendorPassword(
        String(req.params.id),
        req.body.newPassword,
      );
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'VENDOR_PASSWORD_RESET',
        targetType: 'HOTEL',
        targetId: String(req.params.id),
        newValue: { vendorUserId: result.vendorUserId },
      });
      sendSuccess(res, result, 'Vendor password reset successfully');
    } catch (error) {
      next(error);
    }
  }

  async getHotelDashboard(req, res, next) {
    try {
      const stats = await orderRepository.getDashboardStatsByHotel(
        String(req.params.id),
      );
      sendSuccess(res, { stats }, 'Hotel dashboard retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async listAllOrders(req, res, next) {
    try {
      const result = await orderService.listAdminOrders(req.query);
      sendSuccess(
        res,
        result.items,
        'Orders retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async listHotelOrders(req, res, next) {
    try {
      const result = await orderService.listVendorOrders(
        String(req.params.id),
        req.query,
      );
      sendSuccess(
        res,
        result.items,
        'Hotel orders retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async getHotelTodayOrdersSummary(req, res, next) {
    try {
      const summary = await orderService.getTodayOrdersSummary(
        String(req.params.id),
      );
      sendSuccess(res, summary, 'Hotel today order summary retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateHotelOrderStatus(req, res, next) {
    try {
      const order = await orderService.updateVendorOrderStatus(
        String(req.params.id),
        String(req.params.orderId),
        req.body,
      );
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'ADMIN_ORDER_STATUS_UPDATED',
        targetType: 'ORDER',
        targetId: String(req.params.orderId),
        newValue: { hotelId: String(req.params.id), ...req.body },
      });
      sendSuccess(res, order, 'Order status updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async getHotelOrderKot(req, res, next) {
    try {
      const kot = await orderService.getKotPrintData(
        String(req.params.id),
        String(req.params.orderId),
      );
      sendSuccess(res, kot, 'Kitchen order ticket retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async listHotelTables(req, res, next) {
    try {
      const tables = await tableService.listTables(String(req.params.id));
      sendSuccess(res, tables, 'Hotel tables retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async bulkAddHotelTables(req, res, next) {
    try {
      const tables = await tableService.bulkAddTables(
        String(req.params.id),
        req.body,
      );
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'ADMIN_BULK_TABLES_ADDED',
        targetType: 'HOTEL',
        targetId: String(req.params.id),
        newValue: { count: tables.length, ...req.body },
      });
      sendCreated(res, tables, `${tables.length} tables created successfully`);
    } catch (error) {
      next(error);
    }
  }

  async getHotelTableAnalytics(req, res, next) {
    try {
      const analytics = await tableService.getTableWiseAnalytics(
        String(req.params.id),
        req.query,
      );
      sendSuccess(res, analytics, 'Hotel table analytics retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async getHotelTableLatestQr(req, res, next) {
    try {
      const qr = await tableService.getLatestQrCode(
        String(req.params.id),
        String(req.params.tableId),
      );
      sendSuccess(res, qr, 'Latest table QR retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async generateHotelTableQr(req, res, next) {
    try {
      const qr = await tableService.generateQrCode(
        String(req.params.id),
        String(req.params.tableId),
      );
      sendCreated(res, qr, 'Table QR generated successfully');
    } catch (error) {
      next(error);
    }
  }

  async downloadHotelTableQr(req, res, next) {
    try {
      const { filename, svg } = await tableService.getDownloadableQrSvg(
        String(req.params.id),
        String(req.params.tableId),
      );
      res.setHeader('Content-Type', 'image/svg+xml; charset=utf-8');
      res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
      res.status(200).send(svg);
    } catch (error) {
      next(error);
    }
  }

  async deleteHotel(req, res, next) {
    try {
      const result = await hotelsService.deleteHotelPermanently(
        String(req.params.id),
      );
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'HOTEL_DELETED',
        targetType: 'HOTEL',
        targetId: result.id,
        newValue: {
          name: result.name,
          deletedUsersCount: result.deletedUsersCount,
        },
      });
      sendSuccess(res, result, 'Hotel and associated users deleted permanently');
    } catch (error) {
      next(error);
    }
  }

  async listUsers(req, res, next) {
    try {
      const result = await adminService.listUsers(req.query);
      sendSuccess(res, result.items, 'Users retrieved successfully', result.meta);
    } catch (error) {
      next(error);
    }
  }

  async deleteUser(req, res, next) {
    try {
      const result = await adminService.deleteUser(
        String(req.params.id),
        req.user?.id,
      );
      await auditLogsService.record({
        ...buildAuditMeta(req),
        action: 'USER_DELETED',
        targetType: 'USER',
        targetId: result.id,
        newValue: { email: result.email, role: result.role },
      });
      sendSuccess(res, result, 'User deleted permanently');
    } catch (error) {
      next(error);
    }
  }
}

const adminController = new AdminController();

module.exports = {
  AdminController,
  adminController,
};
