function toAuthUserView(user, hotelId) {
  return {
    id: user.id,
    email: user.email,
    fullName: user.fullName,
    phone: user.phone ?? null,
    role: user.role,
    hotelId,
    isActive: user.isActive,
  };
}

module.exports = { toAuthUserView };
