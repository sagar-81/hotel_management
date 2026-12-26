function toAuthUserView(user, hotelId, membership = null) {
  return {
    id: user.id,
    email: user.email,
    fullName: user.fullName,
    phone: user.phone ?? null,
    role: user.role,
    hotelId,
    isActive: user.isActive,
    isPrimaryOwner: membership ? Boolean(membership.isPrimaryOwner) : true,
    permissions: membership?.permissions ?? null,
  };
}

module.exports = { toAuthUserView };
