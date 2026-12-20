import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/services/voice_alert_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/utils/file_downloader.dart';
import 'package:hotel_management/core/utils/media_url.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';

/// Hotel branding metadata rendered on the Royal Letterhead ("Raja Letter") bill.
class BillHotelProfile {
  const BillHotelProfile({
    required this.name,
    this.logoUrl,
    this.coverImageUrl,
    this.address,
    this.phone,
    this.email,
    this.currency = 'INR',
    this.gstEnabled = false,
    this.gstPercentage = 0.0,
    this.upiId,
    this.upiPayeeName,
    this.googleReviewUrl,
  });

  final String name;
  final String? logoUrl;
  final String? coverImageUrl;
  final String? address;
  final String? phone;
  final String? email;
  final String currency;
  final bool gstEnabled;
  final double gstPercentage;
  final String? upiId;
  final String? upiPayeeName;
  final String? googleReviewUrl;

  bool get hasUpi => upiId != null && upiId!.trim().isNotEmpty;

  factory BillHotelProfile.fromPublicHotelInfo(PublicHotelInfo hotel) {
    final addr = hotel.fullFormattedAddress.trim();
    return BillHotelProfile(
      name: hotel.name,
      logoUrl: (hotel.logoUrl != null && hotel.logoUrl!.trim().isNotEmpty)
          ? hotel.logoUrl!.trim()
          : null,
      coverImageUrl:
          (hotel.coverImageUrl != null && hotel.coverImageUrl!.trim().isNotEmpty)
              ? hotel.coverImageUrl!.trim()
              : (hotel.galleryImages.isNotEmpty ? hotel.galleryImages.first : null),
      address: addr.isNotEmpty ? addr : null,
      phone: hotel.effectivePhone,
      email: hotel.contactEmail,
      currency: hotel.currency,
      gstEnabled: hotel.gstEnabled,
      gstPercentage: hotel.gstPercentage,
      upiId: hotel.upiId?.trim(),
      upiPayeeName: hotel.upiPayeeName?.trim(),
      googleReviewUrl: hotel.googleReviewUrl?.trim(),
    );
  }

  factory BillHotelProfile.fromVendorJson(
    Map<String, dynamic> json, {
    String? fallbackName,
  }) {
    final parts = <String>[
      for (final k in const ['address', 'city', 'state', 'postalCode', 'country'])
        if (json[k] != null && json[k].toString().trim().isNotEmpty)
          json[k].toString().trim(),
    ];
    final logo = resolveMediaUrl(json['logoUrl']?.toString());
    final cover = resolveMediaUrl(json['coverImageUrl']?.toString());
    final imgs = resolveMediaUrlList(json['images']);
    final phone = (json['contactPhone']?.toString().trim().isNotEmpty == true)
        ? json['contactPhone'].toString().trim()
        : json['ownerMobile']?.toString().trim();

    return BillHotelProfile(
      name: (json['name']?.toString().trim().isNotEmpty == true)
          ? json['name'].toString().trim()
          : (fallbackName ?? AppConstants.appName),
      logoUrl: logo.isNotEmpty ? logo : null,
      coverImageUrl: cover.isNotEmpty ? cover : (imgs.isNotEmpty ? imgs.first : null),
      address: parts.isNotEmpty ? parts.join(', ') : null,
      phone: (phone != null && phone.isNotEmpty) ? phone : null,
      email: json['contactEmail']?.toString().trim(),
      currency: json['currency']?.toString() ?? 'INR',
      gstEnabled: json['gstEnabled'] == true,
      gstPercentage:
          double.tryParse(json['gstPercentage']?.toString() ?? '0') ?? 0.0,
      upiId: json['upiId']?.toString().trim(),
      upiPayeeName: json['upiPayeeName']?.toString().trim(),
      googleReviewUrl: json['googleReviewUrl']?.toString().trim(),
    );
  }
}

/// Normalized line item for the Royal Letterhead Bill.
class BillOrderLineItem {
  const BillOrderLineItem({
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.variantLabel,
  });

  final String productName;
  final int quantity;
  final double unitPrice;
  final double lineTotal;
  final String? variantLabel;
}

/// Normalized order payload consumed by both Customer & Vendor Royal Bill views.
class BillOrderData {
  const BillOrderData({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.isPaid,
    required this.tableLabel,
    required this.subtotalAmount,
    required this.discountAmount,
    required this.taxAmount,
    required this.platformFeeAmount,
    required this.tipAmount,
    required this.totalAmount,
    required this.items,
    this.isTakeaway = false,
    this.couponCode,
    this.customerName,
    this.customerPhone,
    this.waiterName,
    this.timestamp,
    this.paymentSplit,
  });

  final String id;
  final String orderNumber;
  final String status;
  final bool isPaid;
  final String tableLabel;
  final double subtotalAmount;
  final double discountAmount;
  final double taxAmount;
  final double platformFeeAmount;
  final double tipAmount;
  final double totalAmount;
  final List<BillOrderLineItem> items;
  final bool isTakeaway;
  final String? couponCode;
  final String? customerName;
  final String? customerPhone;
  final String? waiterName;
  final String? timestamp;
  final Map<String, dynamic>? paymentSplit;

  factory BillOrderData.fromCustomerOrder(
    CustomerOrder order, {
    String? tableLabel,
  }) {
    final resolvedTable = order.isTakeaway
        ? 'Takeaway / Parcel'
        : (tableLabel != null && tableLabel.trim().isNotEmpty)
            ? tableLabel.trim()
            : (order.tableNumber != null && order.tableNumber!.trim().isNotEmpty)
                ? 'Table ${order.tableNumber}'
                : 'Dine-In';

    return BillOrderData(
      id: order.id,
      orderNumber: order.orderNumber,
      status: order.status,
      isPaid: order.isPaid,
      isTakeaway: order.isTakeaway,
      tableLabel: resolvedTable,
      subtotalAmount: double.tryParse(order.subtotalAmount) ?? 0.0,
      discountAmount: double.tryParse(order.discountAmount) ?? 0.0,
      taxAmount: double.tryParse(order.taxAmount) ?? 0.0,
      platformFeeAmount: double.tryParse(order.platformFeeAmount) ?? 0.0,
      tipAmount: double.tryParse(order.tipAmount) ?? 0.0,
      totalAmount: double.tryParse(order.totalAmount) ?? 0.0,
      couponCode: order.couponCode,
      customerName: order.customerName,
      customerPhone: order.customerPhone,
      waiterName: order.waiter?.name,
      timestamp: order.createdAt ?? order.updatedAt,
      paymentSplit: order.paymentSplit,
      items: order.items.map((item) {
        final parsed = _splitDishAndVariant(item.productName, null);
        return BillOrderLineItem(
          productName: parsed.$1,
          variantLabel: parsed.$2,
          quantity: item.quantity,
          unitPrice: double.tryParse(item.unitPrice) ?? 0.0,
          lineTotal: double.tryParse(item.lineTotal) ?? 0.0,
        );
      }).toList(),
    );
  }

  factory BillOrderData.fromVendorOrderJson(Map<String, dynamic> o) {
    final status = (o['status']?.toString() ?? 'PENDING').toUpperCase();
    final paymentStatus =
        (o['paymentStatus']?.toString() ?? '').toUpperCase();
    final isPaid = status == 'PAID' || paymentStatus == 'PAID';
    final isTakeaway = o['isTakeaway'] == true;
    final tableMap = o['table'] as Map<String, dynamic>?;
    final tableNum =
        tableMap?['tableNumber']?.toString() ?? o['tableNumber']?.toString();
    final waiterMap = o['waiter'] as Map<String, dynamic>?;
    final rawItems = (o['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return BillOrderData(
      id: o['id']?.toString() ?? '',
      orderNumber: o['orderNumber']?.toString() ?? o['id']?.toString() ?? '',
      status: status,
      isPaid: isPaid,
      isTakeaway: isTakeaway,
      tableLabel: isTakeaway
          ? 'Takeaway / Parcel'
          : (tableNum != null && tableNum.isNotEmpty)
              ? 'Table $tableNum'
              : 'Dine-In',
      subtotalAmount:
          double.tryParse(o['subtotalAmount']?.toString() ?? '0') ?? 0.0,
      discountAmount:
          double.tryParse(o['discountAmount']?.toString() ?? '0') ?? 0.0,
      taxAmount: double.tryParse(o['taxAmount']?.toString() ?? '0') ?? 0.0,
      platformFeeAmount:
          double.tryParse(o['platformFeeAmount']?.toString() ?? '0') ?? 0.0,
      tipAmount: double.tryParse(o['tipAmount']?.toString() ?? '0') ?? 0.0,
      totalAmount: double.tryParse(o['totalAmount']?.toString() ?? '0') ?? 0.0,
      couponCode: o['couponCode']?.toString(),
      customerName: o['customerName']?.toString(),
      customerPhone: o['customerPhone']?.toString(),
      waiterName: waiterMap?['name']?.toString(),
      timestamp: extractOrderTimestamp(o),
      paymentSplit: o['paymentSplit'] as Map<String, dynamic>?,
      items: rawItems.map((item) {
        final rawName = item['productName']?.toString() ?? 'Dish';
        final selVar = item['selectedVariant'] as Map<String, dynamic>?;
        final parsed = _splitDishAndVariant(
          rawName,
          selVar?['name']?.toString(),
        );
        return BillOrderLineItem(
          productName: parsed.$1,
          variantLabel: parsed.$2,
          quantity: (item['quantity'] as num?)?.toInt() ?? 1,
          unitPrice:
              double.tryParse(item['unitPrice']?.toString() ?? '0') ?? 0.0,
          lineTotal:
              double.tryParse(item['lineTotal']?.toString() ?? '0') ?? 0.0,
        );
      }).toList(),
    );
  }

  static (String, String?) _splitDishAndVariant(
    String rawName,
    String? explicitVariant,
  ) {
    final m = RegExp(r'^(.*)\s\(([^)]+)\)$').firstMatch(rawName.trim());
    final dish = m != null ? m.group(1)!.trim() : rawName.trim();
    final variant = (explicitVariant != null && explicitVariant.trim().isNotEmpty)
        ? explicitVariant.trim()
        : m?.group(2)?.trim();
    return (dish, variant);
  }
}

/// Displays and downloads a Royal Letterhead ("Raja Letter") Hotel Tax Invoice.
class RoyalBillService {
  RoyalBillService._();

  static const Color _royalBurgundy = Color(0xFF6B1D2F);
  static const Color _royalNavy = Color(0xFF172554);
  static const Color _royalGold = Color(0xFFB45309);
  static const Color _royalGoldLight = Color(0xFFF59E0B);
  static const Color _parchmentTop = Color(0xFFFFFDF7);
  static const Color _parchmentBottom = Color(0xFFFCF3DC);

  static String _fmtMoney(double amount) => amount.toStringAsFixed(2);

  static String _currencySymbol(String currency) {
    return currency.toUpperCase() == 'INR' ? '₹' : '$currency ';
  }

  static String _escapeHtml(String raw) {
    return raw
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  static String _sanitizeFilenamePart(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '-').trim();
    return cleaned.isEmpty ? 'bill' : cleaned.replaceAll(RegExp(r'^-+|-+$'), '');
  }

  static String? buildExactUpiPayUrl({
    required String? upiId,
    required String hotelName,
    String? payeeName,
    required double amount,
    required String orderNumber,
  }) {
    final cleanUpi = upiId?.trim() ?? '';
    if (cleanUpi.isEmpty || amount <= 0) return null;
    final cleanPayee =
        (payeeName != null && payeeName.trim().isNotEmpty)
            ? payeeName.trim()
            : hotelName.trim();
    final pn = Uri.encodeComponent(cleanPayee);
    final am = amount.toStringAsFixed(2);
    final tn = Uri.encodeComponent('Order $orderNumber');
    return 'upi://pay?pa=$cleanUpi&pn=$pn&am=$am&cu=INR&tn=$tn';
  }

  static Future<String?> fetchUpiQrSvg(String upiUrl) async {
    try {
      if (!sl.isRegistered<ApiClient>()) return null;
      final res = await sl<ApiClient>().get<Map<String, dynamic>>(
        '/public/upi-qr',
        queryParameters: {'data': upiUrl},
      );
      final svg = res.data?['data']?['svg']?.toString();
      return (svg != null && svg.isNotEmpty) ? svg : null;
    } catch (_) {
      return null;
    }
  }

  static bool shouldShowBillUpiQr(
    BillHotelProfile hotel,
    BillOrderData order,
  ) {
    final st = order.status.toUpperCase();
    return hotel.hasUpi &&
        !order.isPaid &&
        st != 'CANCELLED' &&
        st != 'REJECTED' &&
        order.totalAmount > 0;
  }

  /// Opens the interactive "Raja Letter Type" Royal Hotel Bill modal.
  static Future<void> showBillDialog(
    BuildContext context, {
    required BillHotelProfile hotel,
    required BillOrderData order,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _RoyalBillDialog(hotel: hotel, order: order),
    );
  }

  static String _inferImageMime(String url, String? contentTypeHeader) {
    final ct = contentTypeHeader?.split(';').first.trim().toLowerCase() ?? '';
    if (ct.startsWith('image/')) return ct;
    final lower = url.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    return 'image/jpeg';
  }

  static Future<String?> _toDataUri(String? rawUrl) async {
    final url = rawUrl?.trim() ?? '';
    if (url.isEmpty) return null;
    if (url.startsWith('data:')) return url;
    try {
      final dio = Dio(
        BaseOptions(
          responseType: ResponseType.bytes,
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      final res = await dio.get<List<int>>(url);
      final bytes = res.data;
      if (bytes == null || bytes.isEmpty) return url;
      final mime = _inferImageMime(
        url,
        res.headers.value(Headers.contentTypeHeader),
      );
      final b64 = base64Encode(Uint8List.fromList(bytes));
      return 'data:$mime;base64,$b64';
    } catch (_) {
      return url;
    }
  }

  static Future<BillHotelProfile> _embedImagesForOffline(
    BillHotelProfile hotel,
  ) async {
    final embedded = await Future.wait([
      _toDataUri(hotel.logoUrl),
      _toDataUri(hotel.coverImageUrl),
    ]);
    return BillHotelProfile(
      name: hotel.name,
      logoUrl: embedded[0] ?? hotel.logoUrl,
      coverImageUrl: embedded[1] ?? hotel.coverImageUrl,
      address: hotel.address,
      phone: hotel.phone,
      email: hotel.email,
      currency: hotel.currency,
      gstEnabled: hotel.gstEnabled,
      gstPercentage: hotel.gstPercentage,
      upiId: hotel.upiId,
      upiPayeeName: hotel.upiPayeeName,
      googleReviewUrl: hotel.googleReviewUrl,
    );
  }

  /// Generates and downloads a print-ready Royal Letterhead HTML Bill file
  /// with hotel logo & banner embedded inline so images render offline everywhere.
  static Future<void> downloadBill(
    BuildContext context, {
    required BillHotelProfile hotel,
    required BillOrderData order,
  }) async {
    final upiUrl = shouldShowBillUpiQr(hotel, order)
        ? buildExactUpiPayUrl(
            upiId: hotel.upiId,
            hotelName: hotel.name,
            payeeName: hotel.upiPayeeName,
            amount: order.totalAmount,
            orderNumber: order.orderNumber,
          )
        : null;
    final results = await Future.wait<dynamic>([
      _embedImagesForOffline(hotel),
      if (upiUrl != null) fetchUpiQrSvg(upiUrl),
    ]);
    final offlineHotel = results[0] as BillHotelProfile;
    final upiQrSvg = results.length > 1 ? results[1] as String? : null;
    final html = buildRoyalLetterheadHtml(
      hotel: offlineHotel,
      order: order,
      upiQrSvg: upiQrSvg,
    );
    final hotelSlug = _sanitizeFilenamePart(offlineHotel.name.toLowerCase());
    final orderSlug = _sanitizeFilenamePart(order.orderNumber);
    final status = await downloadTextFile(
      filename: '$hotelSlug-bill-$orderSlug.html',
      content: html,
      mimeType: 'text/html;charset=utf-8',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$status (Open to view or Save as PDF)'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  /// Builds a self-contained "Raja Letterhead" HTML invoice with hotel logo,
  /// background watermark crest, double gold borders, itemized ledger, and print CSS.
  static String buildRoyalLetterheadHtml({
    required BillHotelProfile hotel,
    required BillOrderData order,
    String? upiQrSvg,
  }) {
    final sym = _currencySymbol(hotel.currency);
    final formattedDate = formatOrderDateTime(order.timestamp);
    final dateText = formattedDate.isNotEmpty ? formattedDate : 'Current Date';
    final bgHero = hotel.coverImageUrl ?? hotel.logoUrl ?? '';
    final logoUrl = hotel.logoUrl ?? '';
    final taxable = (order.subtotalAmount - order.discountAmount).clamp(
      0.0,
      double.infinity,
    );

    final rowsHtml = StringBuffer();
    for (var i = 0; i < order.items.length; i++) {
      final item = order.items[i];
      final unit = item.unitPrice > 0
          ? item.unitPrice
          : (item.quantity > 0 ? item.lineTotal / item.quantity : item.lineTotal);
      final variantBadge =
          (item.variantLabel != null && item.variantLabel!.isNotEmpty)
              ? '<span class="var-pill">${_escapeHtml(item.variantLabel!.toUpperCase())}</span>'
              : '';
      rowsHtml.writeln('''
        <tr>
          <td class="c">${i + 1}</td>
          <td><strong>${_escapeHtml(item.productName)}</strong> $variantBadge</td>
          <td class="c">${item.quantity}</td>
          <td class="r">$sym${_fmtMoney(unit)}</td>
          <td class="r"><strong>$sym${_fmtMoney(item.lineTotal)}</strong></td>
        </tr>
      ''');
    }

    final split = order.paymentSplit;
    final splitNote = split != null
        ? '<div class="split-note">Split Payment: Cash $sym${_escapeHtml((split['cashAmount'] ?? 0).toString())} • UPI $sym${_escapeHtml((split['upiAmount'] ?? 0).toString())}${((split['splitCount'] as num?)?.toInt() ?? 1) > 1 ? ' (${split['splitCount']} guests • $sym${split['perPersonAmount']} each)' : ''}</div>'
        : '';

    return '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>Royal Bill • #${_escapeHtml(order.orderNumber)} • ${_escapeHtml(hotel.name)}</title>
<style>
  * { box-sizing: border-box; }
  body {
    margin: 0;
    padding: 24px 12px;
    background: #ece5d5;
    font-family: Georgia, "Times New Roman", serif;
    color: #1f2937;
  }
  .actions {
    max-width: 780px;
    margin: 0 auto 14px auto;
    display: flex;
    justify-content: flex-end;
    gap: 10px;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  }
  .btn {
    border: none;
    border-radius: 8px;
    padding: 10px 18px;
    font-weight: 700;
    font-size: 13px;
    cursor: pointer;
    background: #172554;
    color: #fff;
  }
  .btn-gold { background: #b45309; }
  .sheet {
    position: relative;
    max-width: 780px;
    margin: 0 auto;
    background: linear-gradient(180deg, #fffdf7 0%, #fcf3dc 100%);
    border: 4px solid #6b1d2f;
    padding: 10px;
    box-shadow: 0 20px 50px rgba(0, 0, 0, 0.22);
    overflow: hidden;
  }
  .inner-frame {
    position: relative;
    border: 2px solid #b45309;
    padding: 26px 28px;
    z-index: 2;
  }
  .watermark {
    position: absolute;
    inset: 0;
    display: flex;
    align-items: center;
    justify-content: center;
    pointer-events: none;
    z-index: 1;
    opacity: 0.07;
  }
  .watermark img {
    max-width: 340px;
    max-height: 340px;
    object-fit: contain;
    filter: sepia(35%);
  }
  .watermark-text {
    font-size: 56px;
    font-weight: 900;
    letter-spacing: 6px;
    color: #6b1d2f;
    transform: rotate(-22deg);
    text-transform: uppercase;
    text-align: center;
  }
  .top-banner {
    position: relative;
    overflow: hidden;
    background: linear-gradient(135deg, #172554 0%, #6b1d2f 100%);
    color: #fff;
    padding: 20px 22px;
    border-radius: 6px;
    border: 1.5px solid #f59e0b;
  }
  .banner-bg {
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
    object-fit: cover;
    opacity: 0.24;
    z-index: 0;
    pointer-events: none;
  }
  .banner-inner {
    position: relative;
    z-index: 1;
    display: flex;
    align-items: center;
    gap: 18px;
  }
  .hotel-logo {
    width: 78px;
    height: 78px;
    border-radius: 50%;
    border: 3px solid #f59e0b;
    background: #fff;
    object-fit: cover;
    flex-shrink: 0;
  }
  .hotel-crest-fallback {
    width: 78px;
    height: 78px;
    border-radius: 50%;
    border: 3px solid #f59e0b;
    background: rgba(255, 255, 255, 0.14);
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 32px;
    color: #fde68a;
    flex-shrink: 0;
  }
  .hotel-title {
    margin: 0;
    font-size: 26px;
    font-weight: 800;
    letter-spacing: 0.8px;
    text-transform: uppercase;
    color: #fef3c7;
  }
  .hotel-meta {
    margin: 5px 0 0 0;
    font-size: 12.5px;
    line-height: 1.45;
    color: #f3f4f6;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  }
  .ribbon {
    text-align: center;
    margin: 18px 0 14px 0;
    font-size: 12px;
    font-weight: 800;
    letter-spacing: 2.5px;
    color: #6b1d2f;
    text-transform: uppercase;
    border-top: 1px solid #d97706;
    border-bottom: 1px solid #d97706;
    padding: 7px 0;
    background: rgba(245, 158, 11, 0.08);
  }
  .meta-grid {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 10px 20px;
    font-size: 13px;
    margin-bottom: 16px;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  }
  .meta-box {
    background: rgba(255, 255, 255, 0.65);
    border: 1px solid #e5d5ad;
    border-radius: 6px;
    padding: 10px 12px;
  }
  .meta-line { margin: 3px 0; }
  .stamp-wrap { text-align: right; }
  .stamp {
    display: inline-block;
    padding: 4px 12px;
    border: 2px solid ${order.isPaid ? '#047857' : '#b45309'};
    color: ${order.isPaid ? '#047857' : '#b45309'};
    border-radius: 6px;
    font-weight: 800;
    font-size: 11px;
    letter-spacing: 1.5px;
    text-transform: uppercase;
  }
  table {
    width: 100%;
    border-collapse: collapse;
    margin-top: 6px;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    font-size: 13px;
    background: rgba(255, 255, 255, 0.72);
  }
  th {
    background: #172554;
    color: #fef3c7;
    text-align: left;
    padding: 9px 10px;
    font-size: 12px;
    text-transform: uppercase;
    letter-spacing: 0.6px;
  }
  td {
    padding: 9px 10px;
    border-bottom: 1px dashed #d6c59c;
  }
  .c { text-align: center; }
  .r { text-align: right; }
  .var-pill {
    display: inline-block;
    margin-left: 5px;
    padding: 1px 6px;
    border-radius: 4px;
    font-size: 10px;
    font-weight: 800;
    background: #fef3c7;
    color: #92400e;
    border: 1px solid #f59e0b;
  }
  .summary {
    margin-top: 14px;
    margin-left: auto;
    max-width: 340px;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    font-size: 13px;
  }
  .sum-row {
    display: flex;
    justify-content: space-between;
    padding: 4px 0;
  }
  .grand-total {
    margin-top: 8px;
    padding: 10px 12px;
    background: linear-gradient(135deg, #172554 0%, #6b1d2f 100%);
    color: #fef3c7;
    border: 1px solid #f59e0b;
    border-radius: 6px;
    display: flex;
    justify-content: space-between;
    font-size: 16px;
    font-weight: 800;
  }
  .split-note {
    margin-top: 10px;
    padding: 8px 10px;
    border-radius: 6px;
    background: #ecfdf5;
    border: 1px solid #a7f3d0;
    color: #047857;
    font-size: 12px;
    font-weight: 700;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  }
  .upi-box {
    margin-top: 14px;
    padding: 12px 14px;
    border-radius: 10px;
    background: #fff;
    border: 1.5px solid #d97706;
    display: flex;
    align-items: center;
    gap: 14px;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  }
  .upi-qr svg {
    width: 112px;
    height: 112px;
    display: block;
  }
  .upi-title {
    font-size: 13px;
    font-weight: 800;
    color: #6b1d2f;
  }
  .upi-sub {
    margin-top: 3px;
    font-size: 11.5px;
    color: #374151;
  }
  .upi-pill {
    display: inline-block;
    margin-top: 6px;
    padding: 3px 8px;
    border-radius: 999px;
    background: #ecfdf5;
    border: 1px solid #a7f3d0;
    color: #047857;
    font-size: 11px;
    font-weight: 800;
  }
  .footer {
    margin-top: 22px;
    padding-top: 12px;
    border-top: 1px solid #d97706;
    text-align: center;
    font-size: 12.5px;
    color: #6b1d2f;
  }
  .powered {
    margin-top: 4px;
    font-size: 11px;
    color: #6b7280;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  }
  @media print {
    body { background: #fff; padding: 0; }
    .actions { display: none !important; }
    .sheet { box-shadow: none; max-width: 100%; }
  }
  @media (max-width: 600px) {
    .inner-frame { padding: 14px; }
    .banner-inner { flex-direction: column; text-align: center; }
    .meta-grid { grid-template-columns: 1fr; }
    .stamp-wrap { text-align: left; }
  }
</style>
</head>
<body>
  <div class="actions">
    <button class="btn btn-gold" onclick="window.print()">Print / Save as PDF</button>
  </div>
  <div class="sheet">
    <div class="watermark">
      ${logoUrl.isNotEmpty ? '<img src="${_escapeHtml(logoUrl)}" alt="" onerror="this.style.display=\'none\'" />' : '<div class="watermark-text">${_escapeHtml(hotel.name)}</div>'}
    </div>
    <div class="inner-frame">
      <div class="top-banner">
        ${bgHero.isNotEmpty ? '<img class="banner-bg" src="${_escapeHtml(bgHero)}" alt="" onerror="this.style.display=\'none\'" />' : ''}
        <div class="banner-inner">
          ${logoUrl.isNotEmpty ? '<img class="hotel-logo" src="${_escapeHtml(logoUrl)}" alt="Hotel Logo" onerror="this.style.display=\'none\'" />' : '<div class="hotel-crest-fallback">♛</div>'}
          <div style="flex:1;">
            <h1 class="hotel-title">${_escapeHtml(hotel.name)}</h1>
            <p class="hotel-meta">
              ${hotel.address != null ? '${_escapeHtml(hotel.address!)}<br/>' : ''}
              ${hotel.phone != null ? 'Tel: ${_escapeHtml(hotel.phone!)}' : ''}${hotel.phone != null && hotel.email != null ? ' &nbsp;|&nbsp; ' : ''}${hotel.email != null ? 'Email: ${_escapeHtml(hotel.email!)}' : ''}
              ${hotel.gstEnabled ? '<br/>GSTIN Rate Applied: ${hotel.gstPercentage.toStringAsFixed(2)}%' : ''}
            </p>
          </div>
        </div>
      </div>

      <div class="ribbon">⚜ Official Hotel Tax Invoice • Raja Letterhead Bill ⚜</div>

      <div class="meta-grid">
        <div class="meta-box">
          <div class="meta-line"><strong>Invoice / Order:</strong> #${_escapeHtml(order.orderNumber)}</div>
          <div class="meta-line"><strong>Date &amp; Time:</strong> ${_escapeHtml(dateText)}</div>
          <div class="meta-line"><strong>Service:</strong> ${_escapeHtml(order.tableLabel)}</div>
        </div>
        <div class="meta-box">
          ${order.customerName != null && order.customerName!.trim().isNotEmpty ? '<div class="meta-line"><strong>Guest:</strong> ${_escapeHtml(order.customerName!)}${order.customerPhone != null && order.customerPhone!.trim().isNotEmpty ? ' (${_escapeHtml(order.customerPhone!)})' : ''}</div>' : ''}
          ${order.waiterName != null && order.waiterName!.trim().isNotEmpty ? '<div class="meta-line"><strong>Served By:</strong> ${_escapeHtml(order.waiterName!)}</div>' : ''}
          <div class="stamp-wrap"><span class="stamp">${order.isPaid ? 'PAID &amp; SETTLED' : _escapeHtml(order.status)}</span></div>
        </div>
      </div>

      <table>
        <thead>
          <tr>
            <th class="c" style="width:36px;">#</th>
            <th>Dish Details</th>
            <th class="c" style="width:54px;">Qty</th>
            <th class="r" style="width:92px;">Rate</th>
            <th class="r" style="width:100px;">Amount</th>
          </tr>
        </thead>
        <tbody>
          $rowsHtml
        </tbody>
      </table>

      <div class="summary">
        <div class="sum-row"><span>Item Subtotal</span><span>$sym${_fmtMoney(order.subtotalAmount)}</span></div>
        ${order.discountAmount > 0 ? '<div class="sum-row" style="color:#047857;"><span>Coupon (${_escapeHtml(order.couponCode ?? 'DISCOUNT')})</span><span>- $sym${_fmtMoney(order.discountAmount)}</span></div>' : ''}
        ${order.discountAmount > 0 && order.taxAmount > 0 ? '<div class="sum-row"><span>Taxable Value</span><span>$sym${_fmtMoney(taxable)}</span></div>' : ''}
        ${order.taxAmount > 0 ? '<div class="sum-row"><span>CGST</span><span>$sym${_fmtMoney(order.taxAmount / 2)}</span></div><div class="sum-row"><span>SGST</span><span>$sym${_fmtMoney(order.taxAmount / 2)}</span></div>' : ''}
        ${order.platformFeeAmount > 0 ? '<div class="sum-row"><span>Platform Fee</span><span>$sym${_fmtMoney(order.platformFeeAmount)}</span></div>' : ''}
        ${order.tipAmount > 0 ? '<div class="sum-row" style="color:#047857;"><span>Hotel Tip</span><span>$sym${_fmtMoney(order.tipAmount)}</span></div>' : ''}
        <div class="grand-total"><span>Grand Total</span><span>$sym${_fmtMoney(order.totalAmount)}</span></div>
      </div>

      $splitNote

      ${shouldShowBillUpiQr(hotel, order) && upiQrSvg != null && upiQrSvg.trim().isNotEmpty ? '''
      <div class="upi-box">
        <div class="upi-qr">$upiQrSvg</div>
        <div>
          <div class="upi-title">Scan &amp; Pay Exact $sym${_fmtMoney(order.totalAmount)}</div>
          <div class="upi-sub">PhonePe / GPay / Paytm • Amount is auto-locked</div>
          <div class="upi-sub"><strong>UPI ID:</strong> ${_escapeHtml(hotel.upiId!)}</div>
          <span class="upi-pill">0% Commission • Direct to Hotel</span>
        </div>
      </div>''' : ''}

      <div class="footer">
        <strong>Atithi Devo Bhava • Thank you for dining with ${_escapeHtml(hotel.name)}!</strong>
        <div class="powered">Official Digital Tax Invoice • Powered by ${AppConstants.appName}</div>
      </div>
    </div>
  </div>
</body>
</html>''';
  }
}

class _RoyalBillDialog extends StatelessWidget {
  const _RoyalBillDialog({
    required this.hotel,
    required this.order,
  });

  final BillHotelProfile hotel;
  final BillOrderData order;

  @override
  Widget build(BuildContext context) {
    final sym = RoyalBillService._currencySymbol(hotel.currency);
    final dateText = formatOrderDateTime(order.timestamp);
    final taxable = (order.subtotalAmount - order.discountAmount).clamp(
      0.0,
      double.infinity,
    );
    final bgHero = hotel.coverImageUrl ?? hotel.logoUrl;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 780),
        child: Container(
          decoration: BoxDecoration(
            color: RoyalBillService._parchmentTop,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(10),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          RoyalBillService._parchmentTop,
                          RoyalBillService._parchmentBottom,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: RoyalBillService._royalBurgundy,
                        width: 2.5,
                      ),
                    ),
                    padding: const EdgeInsets.all(5),
                    child: CustomPaint(
                      painter: _RoyalCornerPainter(),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: RoyalBillService._royalGold,
                            width: 1.4,
                          ),
                        ),
                        child: Stack(
                          children: [
                            // Subtle Hotel Logo Background Watermark
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Center(
                                  child: Opacity(
                                    opacity: 0.065,
                                    child: hotel.logoUrl != null
                                        ? Image.network(
                                            hotel.logoUrl!,
                                            width: 220,
                                            height: 220,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, _, _) =>
                                                _WatermarkText(hotel.name),
                                          )
                                        : _WatermarkText(hotel.name),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Royal Letterhead Header Banner (Hotel Logo + BG + Full Details)
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: RoyalBillService._royalGoldLight,
                                        width: 1.4,
                                      ),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          RoyalBillService._royalNavy,
                                          RoyalBillService._royalBurgundy,
                                        ],
                                      ),
                                      image: (bgHero != null && bgHero.isNotEmpty)
                                          ? DecorationImage(
                                              image: NetworkImage(bgHero),
                                              fit: BoxFit.cover,
                                              colorFilter: ColorFilter.mode(
                                                RoyalBillService._royalNavy
                                                    .withValues(alpha: 0.80),
                                                BlendMode.darken,
                                              ),
                                            )
                                          : null,
                                    ),
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 60,
                                          height: 60,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white,
                                            border: Border.all(
                                              color:
                                                  RoyalBillService._royalGoldLight,
                                              width: 2.5,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: hotel.logoUrl != null
                                              ? Image.network(
                                                  hotel.logoUrl!,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, _, _) =>
                                                      const _RoyalCrestFallback(),
                                                )
                                              : const _RoyalCrestFallback(),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                hotel.name.toUpperCase(),
                                                style: const TextStyle(
                                                  fontFamily: 'Georgia',
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: 0.7,
                                                  color: Color(0xFFFEF3C7),
                                                ),
                                              ),
                                              if (hotel.address != null &&
                                                  hotel.address!.isNotEmpty) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                  hotel.address!,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: Colors.white
                                                        .withValues(alpha: 0.90),
                                                  ),
                                                ),
                                              ],
                                              if (hotel.phone != null ||
                                                  hotel.email != null) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  [
                                                    if (hotel.phone != null)
                                                      'Tel: ${hotel.phone}',
                                                    if (hotel.email != null)
                                                      hotel.email!,
                                                  ].join(' • '),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.white
                                                        .withValues(alpha: 0.85),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  // Ornamental Ribbon
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: RoyalBillService._royalGoldLight
                                          .withValues(alpha: 0.12),
                                      border: const Border.symmetric(
                                        horizontal: BorderSide(
                                          color: RoyalBillService._royalGold,
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                    child: const Text(
                                      '⚜ OFFICIAL HOTEL TAX INVOICE • ROYAL BILL ⚜',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: 'Georgia',
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.4,
                                        color: RoyalBillService._royalBurgundy,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  // Invoice Metadata & Royal Stamp
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: const Color(0xFFE5D5AD),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              _MetaLine(
                                                label: 'Order / Bill',
                                                value: '#${order.orderNumber}',
                                              ),
                                              _MetaLine(
                                                label: 'Service',
                                                value: order.tableLabel,
                                              ),
                                              if (dateText.isNotEmpty)
                                                _MetaLine(
                                                  label: 'Date',
                                                  value: dateText,
                                                ),
                                              if (order.customerName != null &&
                                                  order.customerName!
                                                      .trim()
                                                      .isNotEmpty)
                                                _MetaLine(
                                                  label: 'Guest',
                                                  value:
                                                      '${order.customerName}${order.customerPhone != null && order.customerPhone!.isNotEmpty ? ' (${order.customerPhone})' : ''}',
                                                ),
                                              if (order.waiterName != null &&
                                                  order.waiterName!
                                                      .trim()
                                                      .isNotEmpty)
                                                _MetaLine(
                                                  label: 'Served By',
                                                  value: order.waiterName!,
                                                ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: order.isPaid
                                                  ? const Color(0xFF047857)
                                                  : RoyalBillService._royalGold,
                                              width: 1.8,
                                            ),
                                            color: order.isPaid
                                                ? const Color(0xFFECFDF5)
                                                : const Color(0xFFFEF3C7),
                                          ),
                                          child: Text(
                                            order.isPaid
                                                ? 'PAID & SETTLED'
                                                : order.status,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.9,
                                              color: order.isPaid
                                                  ? const Color(0xFF047857)
                                                  : RoyalBillService
                                                      ._royalBurgundy,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  // Ledger Header
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: RoyalBillService._royalNavy,
                                      borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(8),
                                      ),
                                    ),
                                    child: const Row(
                                      children: [
                                        SizedBox(
                                          width: 24,
                                          child: Text(
                                            '#',
                                            style: TextStyle(
                                              color: Color(0xFFFEF3C7),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Text(
                                            'DISH DETAILS',
                                            style: TextStyle(
                                              color: Color(0xFFFEF3C7),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 34,
                                          child: Text(
                                            'QTY',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Color(0xFFFEF3C7),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 72,
                                          child: Text(
                                            'AMOUNT',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              color: Color(0xFFFEF3C7),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.78),
                                      borderRadius: const BorderRadius.vertical(
                                        bottom: Radius.circular(8),
                                      ),
                                      border: Border.all(
                                        color: const Color(0xFFE5D5AD),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        for (var i = 0;
                                            i < order.items.length;
                                            i++) ...[
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 8,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                SizedBox(
                                                  width: 24,
                                                  child: Text(
                                                    '${i + 1}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Wrap(
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment
                                                            .center,
                                                    spacing: 5,
                                                    children: [
                                                      Text(
                                                        order.items[i]
                                                            .productName,
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                      if (order.items[i]
                                                                  .variantLabel !=
                                                              null &&
                                                          order.items[i]
                                                              .variantLabel!
                                                              .isNotEmpty)
                                                        Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 5,
                                                            vertical: 1,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: const Color(
                                                              0xFFFEF3C7,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(4),
                                                            border: Border.all(
                                                              color: RoyalBillService
                                                                  ._royalGoldLight,
                                                            ),
                                                          ),
                                                          child: Text(
                                                            order.items[i]
                                                                .variantLabel!
                                                                .toUpperCase(),
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 9.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color: Color(
                                                                0xFF92400E,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 34,
                                                  child: Text(
                                                    '×${order.items[i].quantity}',
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 72,
                                                  child: Text(
                                                    '$sym${RoyalBillService._fmtMoney(order.items[i].lineTotal)}',
                                                    textAlign: TextAlign.right,
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (i < order.items.length - 1)
                                            const Divider(
                                              height: 1,
                                              color: Color(0xFFE5D5AD),
                                            ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  // Totals Summary
                                  _SummaryRow(
                                    'Item Subtotal',
                                    '$sym${RoyalBillService._fmtMoney(order.subtotalAmount)}',
                                  ),
                                  if (order.discountAmount > 0)
                                    _SummaryRow(
                                      'Coupon (${order.couponCode ?? 'DISCOUNT'})',
                                      '- $sym${RoyalBillService._fmtMoney(order.discountAmount)}',
                                      color: const Color(0xFF047857),
                                    ),
                                  if (order.discountAmount > 0 &&
                                      order.taxAmount > 0)
                                    _SummaryRow(
                                      'Taxable Amount',
                                      '$sym${RoyalBillService._fmtMoney(taxable)}',
                                    ),
                                  if (order.taxAmount > 0) ...[
                                    _SummaryRow(
                                      'CGST',
                                      '$sym${RoyalBillService._fmtMoney(order.taxAmount / 2)}',
                                    ),
                                    _SummaryRow(
                                      'SGST',
                                      '$sym${RoyalBillService._fmtMoney(order.taxAmount / 2)}',
                                    ),
                                  ],
                                  if (order.platformFeeAmount > 0)
                                    _SummaryRow(
                                      'Platform Fee',
                                      '$sym${RoyalBillService._fmtMoney(order.platformFeeAmount)}',
                                    ),
                                  if (order.tipAmount > 0)
                                    _SummaryRow(
                                      'Hotel Tip',
                                      '$sym${RoyalBillService._fmtMoney(order.tipAmount)}',
                                      color: const Color(0xFF047857),
                                    ),
                                  const SizedBox(height: 8),

                                  // Grand Total Ribbon
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          RoyalBillService._royalNavy,
                                          RoyalBillService._royalBurgundy,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: RoyalBillService._royalGoldLight,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'GRAND TOTAL',
                                          style: TextStyle(
                                            fontFamily: 'Georgia',
                                            color: Color(0xFFFEF3C7),
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        Text(
                                          '$sym${RoyalBillService._fmtMoney(order.totalAmount)}',
                                          style: const TextStyle(
                                            fontFamily: 'Georgia',
                                            color: Color(0xFFFEF3C7),
                                            fontWeight: FontWeight.w900,
                                            fontSize: 17,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (order.paymentSplit != null) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFECFDF5),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: const Color(0xFFA7F3D0),
                                        ),
                                      ),
                                      child: Text(
                                        'Split Payment: Cash $sym${order.paymentSplit!['cashAmount'] ?? 0} • UPI $sym${order.paymentSplit!['upiAmount'] ?? 0}',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF047857),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (RoyalBillService.shouldShowBillUpiQr(
                                    hotel,
                                    order,
                                  )) ...[
                                    const SizedBox(height: 10),
                                    _BillExactUpiQrCard(
                                      hotel: hotel,
                                      order: order,
                                      currencySymbol: sym,
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  const Divider(
                                    height: 1,
                                    color: RoyalBillService._royalGold,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Atithi Devo Bhava • Thank you for dining with ${hotel.name}!',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontFamily: 'Georgia',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: RoyalBillService._royalBurgundy,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Digital Tax Invoice • Powered by ${AppConstants.appName}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Modal Bottom Action Bar
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(18),
                  ),
                  border: Border(
                    top: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                    if (order.isPaid &&
                        hotel.googleReviewUrl != null &&
                        hotel.googleReviewUrl!.trim().isNotEmpty)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFB45309),
                          side: const BorderSide(color: Color(0xFFF59E0B)),
                        ),
                        onPressed: () => launchExternalContact(
                          context,
                          uriString: hotel.googleReviewUrl!.trim(),
                          displayValue: hotel.googleReviewUrl!.trim(),
                        ),
                        icon: const Icon(
                          Icons.star_rounded,
                          size: 18,
                          color: Color(0xFFF59E0B),
                        ),
                        label: const Text('Rate 5★ on Google'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => VoiceAlertService.printCurrentPage(),
                      icon: const AppSvgIcon(
                        assetPath: AppSvgAssets.print,
                        size: 18,
                      ),
                      label: const Text('Print'),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: RoyalBillService._royalBurgundy,
                        foregroundColor: const Color(0xFFFEF3C7),
                      ),
                      onPressed: () => RoyalBillService.downloadBill(
                        context,
                        hotel: hotel,
                        order: order,
                      ),
                      icon: const AppSvgIcon(
                        assetPath: AppSvgAssets.download,
                        size: 18,
                      ),
                      label: const Text('Download Bill'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoyalCrestFallback extends StatelessWidget {
  const _RoyalCrestFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: RoyalBillService._royalNavy,
      child: const Center(
        child: Icon(
          Icons.workspace_premium_rounded,
          color: RoyalBillService._royalGoldLight,
          size: 32,
        ),
      ),
    );
  }
}

class _WatermarkText extends StatelessWidget {
  const _WatermarkText(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.35,
      child: Text(
        name.toUpperCase(),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Georgia',
          fontSize: 34,
          fontWeight: FontWeight.w900,
          letterSpacing: 4,
          color: RoyalBillService._royalBurgundy,
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(fontSize: 12, color: Colors.black87),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: color ?? Colors.grey.shade800,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              color: color ?? Colors.black87,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints traditional royal corner bracket flourishes on the Raja Letterhead card.
class _RoyalCornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = RoyalBillService._royalGold
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    const len = 18.0;
    const inset = 6.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(inset, inset + len)
        ..lineTo(inset, inset)
        ..lineTo(inset + len, inset),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - inset - len, inset)
        ..lineTo(size.width - inset, inset)
        ..lineTo(size.width - inset, inset + len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(inset, size.height - inset - len)
        ..lineTo(inset, size.height - inset)
        ..lineTo(inset + len, size.height - inset),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - inset - len, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BillExactUpiQrCard extends StatefulWidget {
  const _BillExactUpiQrCard({
    required this.hotel,
    required this.order,
    required this.currencySymbol,
  });

  final BillHotelProfile hotel;
  final BillOrderData order;
  final String currencySymbol;

  @override
  State<_BillExactUpiQrCard> createState() => _BillExactUpiQrCardState();
}

class _BillExactUpiQrCardState extends State<_BillExactUpiQrCard> {
  Future<String?>? _qrFuture;
  String? _lastUrl;

  @override
  void initState() {
    super.initState();
    _ensureFuture();
  }

  @override
  void didUpdateWidget(covariant _BillExactUpiQrCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureFuture();
  }

  String? get _upiUrl => RoyalBillService.buildExactUpiPayUrl(
    upiId: widget.hotel.upiId,
    hotelName: widget.hotel.name,
    payeeName: widget.hotel.upiPayeeName,
    amount: widget.order.totalAmount,
    orderNumber: widget.order.orderNumber,
  );

  void _ensureFuture() {
    final nextUrl = _upiUrl;
    if (nextUrl != null && nextUrl != _lastUrl) {
      _lastUrl = nextUrl;
      _qrFuture = RoyalBillService.fetchUpiQrSvg(nextUrl);
    }
  }

  @override
  Widget build(BuildContext context) {
    final upiUrl = _upiUrl;
    final upiId = widget.hotel.upiId?.trim() ?? '';
    if (upiUrl == null || upiId.isEmpty) return const SizedBox.shrink();
    final amtText = RoyalBillService._fmtMoney(widget.order.totalAmount);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: RoyalBillService._royalGold,
          width: 1.4,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FutureBuilder<String?>(
            future: _qrFuture,
            builder: (_, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  width: 96,
                  height: 96,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              final svg = snap.data;
              if (svg == null || svg.isEmpty) {
                return Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.qr_code_2_rounded,
                    size: 48,
                    color: RoyalBillService._royalBurgundy,
                  ),
                );
              }
              return Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: SvgPicture.string(svg, width: 92, height: 92),
              );
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scan & Pay Exact ${widget.currencySymbol}$amtText',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: RoyalBillService._royalBurgundy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Locked amount in GPay / PhonePe / Paytm • 0% Fee',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  'UPI: $upiId',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => launchExternalContact(
                        context,
                        uriString: upiUrl,
                        displayValue: upiId,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 14),
                      label: const Text(
                        'Pay App',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: upiId));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('UPI ID copied!')),
                        );
                      },
                      icon: const Icon(Icons.copy_outlined, size: 13),
                      label: const Text(
                        'Copy UPI',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
