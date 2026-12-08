function toHotelDto(hotel) {
  return {
    id: hotel.id,
    hotelCode: hotel.hotelCode,
    name: hotel.name,
    slug: hotel.slug,
    ownerName: hotel.ownerName ?? null,
    ownerEmail: hotel.ownerEmail ?? null,
    ownerMobile: hotel.ownerMobile ?? null,
    email: hotel.email ?? null,
    phone: hotel.phone ?? null,
    address: hotel.address ?? null,
    city: hotel.city ?? null,
    state: hotel.state ?? null,
    country: hotel.country ?? null,
    postalCode: hotel.postalCode ?? null,
    logoUrl: hotel.logoUrl ?? null,
    coverImageUrl: hotel.coverImageUrl ?? null,
    category: hotel.category ?? null,
    currency: hotel.currency,
    taxRate: String(hotel.taxRate),
    status: hotel.status,
    lastActivityAt: hotel.lastActivityAt ?? null,
    archivedAt: hotel.archivedAt ?? null,
    createdAt: hotel.createdAt,
    updatedAt: hotel.updatedAt,
  };
}

module.exports = { toHotelDto };
