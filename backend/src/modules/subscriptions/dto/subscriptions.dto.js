function toPlanDto(plan) {
  return {
    id: plan.id,
    name: plan.name,
    code: plan.code,
    description: plan.description ?? null,
    planType: plan.planType,
    monthlyPrice: String(plan.monthlyPrice),
    yearlyPrice: String(plan.yearlyPrice),
    trialDays: plan.trialDays,
    durationDays: plan.durationDays ?? null,
    maxHotels: plan.maxHotels,
    maxMenuItems: plan.maxMenuItems,
    maxStaffAccounts: plan.maxStaffAccounts,
    maxTables: plan.maxTables,
    features: plan.features || {},
    isActive: plan.isActive,
    archivedAt: plan.archivedAt ?? null,
    createdAt: plan.createdAt,
    updatedAt: plan.updatedAt,
  };
}

function toSubscriptionDto(sub) {
  return {
    id: sub.id,
    hotelId: sub.hotelId,
    planId: sub.planId,
    subscriptionType: sub.subscriptionType,
    billingCycle: sub.billingCycle,
    status: sub.status,
    isPermanent: sub.isPermanent,
    startsAt: sub.startsAt,
    expiresAt: sub.expiresAt ?? null,
    renewedAt: sub.renewedAt ?? null,
    cancelledAt: sub.cancelledAt ?? null,
    priceAmount: String(sub.priceAmount),
    notes: sub.notes ?? null,
    plan: sub.plan ? toPlanDto(sub.plan) : undefined,
    createdAt: sub.createdAt,
    updatedAt: sub.updatedAt,
  };
}

function toSubscriptionHistoryDto(entry) {
  return {
    id: entry.id,
    hotelId: entry.hotelId,
    subscriptionId: entry.subscriptionId,
    fromPlanId: entry.fromPlanId ?? null,
    toPlanId: entry.toPlanId ?? null,
    action: entry.action,
    previousExpiresAt: entry.previousExpiresAt ?? null,
    newExpiresAt: entry.newExpiresAt ?? null,
    performedBy: entry.performedBy ?? null,
    reason: entry.reason ?? null,
    createdAt: entry.createdAt,
  };
}

module.exports = {
  toPlanDto,
  toSubscriptionDto,
  toSubscriptionHistoryDto,
};
