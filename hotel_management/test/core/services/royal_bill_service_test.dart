import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/core/services/royal_bill_service.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';

void main() {
  group('RoyalBillService', () {
    test('builds Raja Letterhead HTML with hotel logo, address, items, GST & paid stamp', () {
      const hotel = BillHotelProfile(
        name: 'Hotel Rajwada',
        logoUrl: 'https://example.com/logo.png',
        coverImageUrl: 'https://example.com/cover.jpg',
        address: 'MG Road, Pune',
        phone: '9876543210',
        email: 'desk@rajwada.in',
        gstEnabled: true,
        gstPercentage: 5.0,
      );

      final order = BillOrderData.fromCustomerOrder(
        const CustomerOrder(
          id: 'ord-1',
          orderNumber: 'ORD-101',
          status: 'PAID',
          paymentStatus: 'PAID',
          subtotalAmount: '500.00',
          discountAmount: '50.00',
          taxAmount: '22.50',
          platformFeeAmount: '10.00',
          tipAmount: '20.00',
          totalAmount: '502.50',
          couponCode: 'ROYAL50',
          customerName: 'Aarav',
          customerPhone: '9988776655',
          items: [
            CustomerOrderItem(
              id: 'i-1',
              productId: 'p-1',
              productName: 'Paneer Tikka Masala (Full)',
              quantity: 2,
              unitPrice: '250.00',
              lineTotal: '500.00',
            ),
          ],
          waiter: AssignedWaiter(id: 'w-1', name: 'Ramesh', phone: '9123456780'),
        ),
        tableLabel: 'Table 4',
      );

      final html = RoyalBillService.buildRoyalLetterheadHtml(
        hotel: hotel,
        order: order,
      );

      expect(html, contains('Hotel Rajwada'));
      expect(html, contains('https://example.com/logo.png'));
      expect(html, contains('MG Road, Pune'));
      expect(html, contains('#ORD-101'));
      expect(html, contains('Paneer Tikka Masala'));
      expect(html, contains('FULL'));
      expect(html, contains('PAID &amp; SETTLED'));
      expect(html, contains('ROYAL50'));
      expect(html, contains('CGST'));
      expect(html, contains('SGST'));
      expect(html, contains('502.50'));
    });

    test('escapes HTML special characters in names cleanly', () {
      const hotel = BillHotelProfile(name: 'Hotel <Crown> & "Spice"');
      final order = BillOrderData.fromVendorOrderJson({
        'id': 'o-2',
        'orderNumber': 'ORD-202',
        'status': 'SERVED',
        'subtotalAmount': '120.00',
        'totalAmount': '120.00',
        'customerName': '<script>alert(1)</script>',
        'items': [
          {
            'productName': 'Dal & Rice',
            'quantity': 1,
            'unitPrice': '120.00',
            'lineTotal': '120.00',
          },
        ],
      });

      final html = RoyalBillService.buildRoyalLetterheadHtml(
        hotel: hotel,
        order: order,
      );

      expect(html, contains('Hotel &lt;Crown&gt; &amp; &quot;Spice&quot;'));
      expect(html, isNot(contains('<script>alert(1)</script>')));
      expect(html, contains('Dal &amp; Rice'));
    });

    test('builds exact-amount UPI link and embeds QR box on unpaid Royal Bill only', () {
      final url = RoyalBillService.buildExactUpiPayUrl(
        upiId: 'rajwada@okicici',
        hotelName: 'Hotel Rajwada',
        payeeName: 'Rajwada Hospitality',
        amount: 485,
        orderNumber: 'ORD-485',
      );
      expect(
        url,
        'upi://pay?pa=rajwada%40okicici'.replaceFirst('%40', '@') ==
                'upi://pay?pa=rajwada@okicici'
            ? 'upi://pay?pa=rajwada@okicici&pn=Rajwada%20Hospitality&am=485.00&cu=INR&tn=Order%20ORD-485'
            : '',
      );

      const hotel = BillHotelProfile(
        name: 'Hotel Rajwada',
        upiId: 'rajwada@okicici',
        upiPayeeName: 'Rajwada Hospitality',
      );

      final unpaidOrder = BillOrderData.fromVendorOrderJson({
        'id': 'o-3',
        'orderNumber': 'ORD-485',
        'status': 'SERVED',
        'subtotalAmount': '485.00',
        'totalAmount': '485.00',
        'items': const [],
      });
      expect(RoyalBillService.shouldShowBillUpiQr(hotel, unpaidOrder), isTrue);

      final unpaidHtml = RoyalBillService.buildRoyalLetterheadHtml(
        hotel: hotel,
        order: unpaidOrder,
        upiQrSvg: '<svg><rect width="10" height="10"/></svg>',
      );
      expect(unpaidHtml, contains('Scan &amp; Pay Exact ₹485.00'));
      expect(unpaidHtml, contains('rajwada@okicici'));
      expect(unpaidHtml, contains('0% Commission'));

      final paidOrder = BillOrderData.fromVendorOrderJson({
        'id': 'o-4',
        'orderNumber': 'ORD-486',
        'status': 'PAID',
        'subtotalAmount': '485.00',
        'totalAmount': '485.00',
        'items': const [],
      });
      expect(RoyalBillService.shouldShowBillUpiQr(hotel, paidOrder), isFalse);
      final paidHtml = RoyalBillService.buildRoyalLetterheadHtml(
        hotel: hotel,
        order: paidOrder,
        upiQrSvg: '<svg></svg>',
      );
      expect(paidHtml, isNot(contains('Scan &amp; Pay Exact')));
    });
  });
}
