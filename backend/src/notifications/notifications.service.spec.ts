import { NotificationPriority, NotificationType, UserRole } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { NotificationsService } from './notifications.service';

const user: AuthenticatedUser = {
  id: 'user-1',
  shopId: 'shop-1',
  fullName: 'Boss',
  phone: '+959000000000',
  username: 'boss',
  role: UserRole.BOSS,
  isActive: true,
};

describe('NotificationsService', () => {
  it('returns only the authenticated user notifications and supports important filtering', async () => {
    const findMany = jest.fn().mockResolvedValue([
      {
        readAt: null,
        user: { notificationPreferences: [] },
        notification: {
          id: 'notification-1',
          type: NotificationType.LOW_STOCK,
          priority: NotificationPriority.CRITICAL,
          title: 'Low stock',
          message: '910 is empty',
          data: { route: 'products' },
          createdAt: new Date('2026-11-29T01:00:00.000Z'),
        },
      },
    ]);
    const prisma = { notificationRecipient: { findMany } };
    const service = new NotificationsService(prisma as never, {} as never, {} as never, {} as never);

    const result = await service.list(user, 'important');

    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({ where: expect.objectContaining({ userId: user.id }) }));
    expect(result[0]).toMatchObject({ id: 'notification-1', priority: NotificationPriority.CRITICAL, isRead: false });
  });

  it('does not create a duplicate unresolved low-stock event', async () => {
    const create = jest.fn();
    const transaction = {
      notification: { findFirst: jest.fn().mockResolvedValue({ id: 'existing' }), create },
      user: { findMany: jest.fn() },
      notificationPreference: { findMany: jest.fn() },
    };
    const prisma = {
      productPackaging: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'packaging-1',
          weightKg: 50,
          packageCount: 0,
          reorderLevelKg: 50,
          product: { id: 'product-1', name: '910', reorderLevelKg: 0 },
        }),
      },
      $transaction: jest.fn(async (callback: (tx: typeof transaction) => unknown) => callback(transaction)),
    };
    const realtime = { publishUser: jest.fn() };
    const fcm = { sendToUser: jest.fn() };
    const service = new NotificationsService(prisma as never, {} as never, realtime as never, fcm as never);

    await service.evaluateLowStock('shop-1', 'packaging-1');

    expect(create).not.toHaveBeenCalled();
    expect(realtime.publishUser).not.toHaveBeenCalled();
  });
});
