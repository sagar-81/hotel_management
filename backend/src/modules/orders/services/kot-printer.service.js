const net = require('net');
const { env } = require('../../../config/environment');
const { logger } = require('../../../config/logger');

class KotPrinterService {
  constructor() {
    this._printerQueues = new Map();
  }

  /**
   * Builds an ESC/POS byte buffer for 58mm/80mm thermal kitchen printers.
   */
  buildEscPosBuffer(kotData) {
    const ESC = '\x1B';
    const GS = '\x1D';
    const INIT = `${ESC}@`;
    const ALIGN_CENTER = `${ESC}a\x01`;
    const ALIGN_LEFT = `${ESC}a\x00`;
    const BOLD_ON = `${ESC}E\x01`;
    const BOLD_OFF = `${ESC}E\x00`;
    const DOUBLE_SIZE = `${GS}!\x11`;
    const NORMAL_SIZE = `${GS}!\x00`;
    const CUT = `${GS}V\x42\x00`;

    const tableLabel = kotData.tableNumber
      ? `TABLE ${kotData.tableNumber}`
      : 'TAKEAWAY';

    const chunks = [
      INIT,
      ALIGN_CENTER,
      BOLD_ON,
      `${kotData.hotelName || env.APP_NAME}\n`,
      DOUBLE_SIZE,
      `${tableLabel}\n`,
      NORMAL_SIZE,
      BOLD_OFF,
      `KOT #${kotData.orderNumber || ''}\n`,
      `${new Date(kotData.createdAt || Date.now()).toLocaleString()}\n`,
      `--------------------------------\n`,
      ALIGN_LEFT,
    ];

    const starters = kotData.starters || [];
    if (starters.length > 0) {
      chunks.push(BOLD_ON, '[ STARTERS ]\n', BOLD_OFF);
      for (const s of starters) {
        const localPart = s.productNameLocal ? ` (${s.productNameLocal})` : '';
        chunks.push(`${s.quantity} x ${s.productName}${localPart}\n`);
        if (s.specialInstructions) {
          chunks.push(`   * Note: ${s.specialInstructions}\n`);
        }
      }
      chunks.push(`--------------------------------\n`);
    }

    const mains = kotData.mainCourses || [];
    if (mains.length > 0) {
      chunks.push(BOLD_ON, '[ LUNCH / MAIN COURSE ]\n', BOLD_OFF);
      for (const m of mains) {
        const localPart = m.productNameLocal ? ` (${m.productNameLocal})` : '';
        chunks.push(`${m.quantity} x ${m.productName}${localPart}\n`);
        if (m.specialInstructions) {
          chunks.push(`   * Note: ${m.specialInstructions}\n`);
        }
      }
      chunks.push(`--------------------------------\n`);
    }

    if (kotData.notes) {
      chunks.push(`Notes: ${kotData.notes}\n`);
      chunks.push(`--------------------------------\n`);
    }

    chunks.push(
      BOLD_ON,
      `TOTAL: ${kotData.currency || 'INR'} ${kotData.totalAmount || '0.00'}\n`,
      BOLD_OFF,
      `STATUS: ${kotData.status || 'PENDING'} | PAID: ${kotData.isPaid ? 'YES' : 'NO'}\n`,
      `\n\n\n`,
      CUT,
    );

    return Buffer.from(chunks.join(''), 'utf8');
  }

  /**
   * Sends a KOT directly over TCP (raw port 9100) to a LAN/Wi-Fi ESC/POS printer.
   * Queues per printer host:port so simultaneous orders (Table 1, 2, 3) never collide.
   */
  sendToNetworkPrinter({ host, port = 9100, kotData, timeoutMs = 3500 }) {
    if (!host) {
      return Promise.resolve({
        printed: false,
        reason: 'No kitchen printer IP configured',
      });
    }

    const key = `${host}:${Number(port) || 9100}`;
    const prev = this._printerQueues.get(key) || Promise.resolve();
    const job = prev
      .catch(() => {})
      .then(() => this._writeTcpSocket({ host, port, kotData, timeoutMs }));

    this._printerQueues.set(key, job);
    return job;
  }

  _writeTcpSocket({ host, port = 9100, kotData, timeoutMs = 3500 }) {
    const buffer = this.buildEscPosBuffer(kotData);

    return new Promise((resolve) => {
      const socket = new net.Socket();
      let settled = false;

      const finish = (result) => {
        if (settled) return;
        settled = true;
        socket.destroy();
        resolve(result);
      };

      socket.setTimeout(timeoutMs);

      socket.connect(Number(port) || 9100, host, () => {
        socket.write(buffer, () => {
          socket.end();
          finish({ printed: true, host, port: Number(port) || 9100 });
        });
      });

      socket.on('timeout', () => {
        logger.warn({ host, port }, 'Kitchen printer TCP timeout');
        finish({ printed: false, reason: 'Printer connection timed out' });
      });

      socket.on('error', (err) => {
        logger.warn({ err, host, port }, 'Kitchen printer TCP error');
        finish({ printed: false, reason: err.message });
      });
    });
  }
}

const kotPrinterService = new KotPrinterService();

module.exports = {
  KotPrinterService,
  kotPrinterService,
};
