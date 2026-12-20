const { Server: SocketIOServer } = require('socket.io');
const { Op } = require('sequelize');
const { corsOptions } = require('../config/cors');
const { logger } = require('../config/logger');
const {
  MessageDeliveryStatus,
  OrderStatus,
  UserRole,
} = require('../core/constants/roles');
const { verifyAccessToken } = require('../core/utils/jwt');
const { Order, SupportMessage } = require('../database/models');

let ioInstance = null;
const tableCartStore = new Map();

function initializeSocketIO(server) {
  const io = new SocketIOServer(server, {
    cors: corsOptions,
    path: '/socket.io',
  });

  io.use((socket, next) => {
    const token =
      typeof socket.handshake.auth?.token === 'string'
        ? socket.handshake.auth.token
        : undefined;

    if (!token) {
      next();
      return;
    }

    try {
      const payload = verifyAccessToken(token);
      socket.data.user = {
        id: payload.sub,
        email: payload.email,
        role: payload.role,
        hotelId: payload.hotelId ?? null,
      };
      next();
    } catch {
      next(new Error('Invalid authentication token'));
    }
  });

  io.on('connection', (socket) => {
    const user = socket.data.user;

    if (user?.role === UserRole.ADMIN) {
      void socket.join('admin:chats');
      void socket.join('admin:global');
      logger.debug({ socketId: socket.id }, 'Admin joined admin rooms');
    }

    if (
      [
        UserRole.HOTEL_VENDOR,
        UserRole.WAITER,
        UserRole.KITCHEN_STAFF,
      ].includes(user?.role) &&
      user.hotelId
    ) {
      const hotelRoom = `hotel:${user.hotelId}`;
      void socket.join(hotelRoom);
      void emitHotelPendingCount(user.hotelId, socket);
      logger.debug({ socketId: socket.id, hotelRoom }, 'Hotel staff joined hotel room');
    }

    socket.on('hotel:join', (hotelId) => {
      if (typeof hotelId === 'string' && hotelId.trim().length > 0) {
        // Guests only join the public stock room; never private order/KOT rooms.
        void socket.join(`hotel:${hotelId.trim()}:public`);
      }
    });

    socket.on('order:join', (orderId) => {
      if (typeof orderId === 'string' && orderId.trim().length > 0) {
        void socket.join(`order:${orderId.trim()}`);
      }
    });

    socket.on('table:join', (data) => {
      const hotelId = typeof data?.hotelId === 'string' ? data.hotelId.trim() : '';
      const tableId = typeof data?.tableId === 'string' ? data.tableId.trim() : '';
      if (!hotelId || !tableId) return;
      const room = `table:${hotelId}:${tableId}`;
      void socket.join(room);
      socket.emit('table:cart_updated', {
        hotelId,
        tableId,
        items: tableCartStore.get(room) || [],
      });
    });

    socket.on('table:cart_set', (data) => {
      const hotelId = typeof data?.hotelId === 'string' ? data.hotelId.trim() : '';
      const tableId = typeof data?.tableId === 'string' ? data.tableId.trim() : '';
      if (!hotelId || !tableId) return;
      const room = `table:${hotelId}:${tableId}`;
      const items = Array.isArray(data?.items) ? data.items.slice(0, 60) : [];
      tableCartStore.set(room, items);
      io.to(room).emit('table:cart_updated', {
        hotelId,
        tableId,
        items,
        updatedBy: typeof data?.updatedBy === 'string' ? data.updatedBy : 'Guest',
      });
    });

    socket.on('table:cart_clear', (data) => {
      const hotelId = typeof data?.hotelId === 'string' ? data.hotelId.trim() : '';
      const tableId = typeof data?.tableId === 'string' ? data.tableId.trim() : '';
      if (!hotelId || !tableId) return;
      const room = `table:${hotelId}:${tableId}`;
      tableCartStore.delete(room);
      io.to(room).emit('table:cart_updated', {
        hotelId,
        tableId,
        items: [],
      });
    });

    const joinChatRoom = (ticketId) => {
      if (typeof ticketId === 'string' && ticketId.trim().length > 0) {
        const cleanId = ticketId.trim();
        void socket.join(`support:${cleanId}`);
        void socket.join(`chat:${cleanId}`);
      }
    };

    socket.on('support:join', joinChatRoom);
    socket.on('chat:join', joinChatRoom);

    socket.on('chat:typing', (data) => {
      const ticketId =
        typeof data?.ticketId === 'string' ? data.ticketId.trim() : '';
      if (!ticketId) return;

      socket.to(`chat:${ticketId}`).emit('chat:typing', {
        ticketId,
        senderRole: user?.role ?? UserRole.CUSTOMER,
        isTyping: Boolean(data?.isTyping),
      });
    });

    socket.on('chat:mark_delivered', async (data) => {
      try {
        const ticketId =
          typeof data?.ticketId === 'string' ? data.ticketId.trim() : '';
        if (!ticketId) return;

        const receiverRole = user?.role ?? UserRole.CUSTOMER;
        const now = new Date();

        await SupportMessage.update(
          {
            deliveryStatus: MessageDeliveryStatus.DELIVERED,
            deliveredAt: now,
          },
          {
            where: {
              ticketId,
              senderRole: { [Op.ne]: receiverRole },
              deliveryStatus: MessageDeliveryStatus.SENT,
            },
          },
        );

        io.to(`chat:${ticketId}`).emit('chat:status_updated', {
          ticketId,
          deliveryStatus: MessageDeliveryStatus.DELIVERED,
          timestamp: now,
          updatedByRole: receiverRole,
        });
      } catch (err) {
        logger.error({ err }, 'chat:mark_delivered failed');
      }
    });

    socket.on('chat:mark_read', async (data) => {
      try {
        const ticketId =
          typeof data?.ticketId === 'string' ? data.ticketId.trim() : '';
        if (!ticketId) return;

        const receiverRole = user?.role ?? UserRole.CUSTOMER;
        const now = new Date();

        await SupportMessage.update(
          {
            deliveryStatus: MessageDeliveryStatus.READ,
            isRead: true,
            readAt: now,
          },
          {
            where: {
              ticketId,
              senderRole: { [Op.ne]: receiverRole },
              deliveryStatus: { [Op.ne]: MessageDeliveryStatus.READ },
            },
          },
        );

        io.to(`chat:${ticketId}`).emit('chat:status_updated', {
          ticketId,
          deliveryStatus: MessageDeliveryStatus.READ,
          timestamp: now,
          updatedByRole: receiverRole,
        });
      } catch (err) {
        logger.error({ err }, 'chat:mark_read failed');
      }
    });

    socket.on('disconnect', (reason) => {
      logger.debug({ socketId: socket.id, reason }, 'Socket disconnected');
    });
  });

  ioInstance = io;
  return io;
}

function getSocketIO() {
  return ioInstance;
}

async function emitHotelPendingCount(hotelId, targetSocket = null) {
  if (!hotelId || (!ioInstance && !targetSocket)) return;
  try {
    const pendingCount = await Order.count({
      where: {
        hotelId,
        status: OrderStatus.PENDING,
      },
    });
    const payload = { hotelId, pendingCount };
    if (targetSocket) {
      targetSocket.emit('order:pending_count', payload);
    } else if (ioInstance) {
      ioInstance.to(`hotel:${hotelId}`).emit('order:pending_count', payload);
    }
  } catch (err) {
    logger.debug({ err, hotelId }, 'emitHotelPendingCount skipped');
  }
}

module.exports = {
  initializeSocketIO,
  getSocketIO,
  emitHotelPendingCount,
};
