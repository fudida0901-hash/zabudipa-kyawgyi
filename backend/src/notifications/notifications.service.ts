import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { NotificationPriority, NotificationType, Prisma, UserRole } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { UsersService } from '../auth/users.service';
import { PrismaService } from '../prisma/prisma.service';
import { RealtimeService } from '../realtime/realtime.service';
import { FcmService } from './fcm.service';
import { RegisterDeviceDto } from './dto/register-device.dto';
import { UpdatePreferenceDto } from './dto/update-preference.dto';
import { NotificationFilter, NotificationPreferenceResponse, NotificationResponse } from './notifications.types';

interface CreateNotificationInput {
  shopId: string;
  type: NotificationType;
  priority: NotificationPriority;
  title: string;
  message: string;
  data?: Record<string, unknown>;
  dedupeKey?: string;
  roles: UserRole[];
}

@Injectable()
export class NotificationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly users: UsersService,
    private readonly realtime: RealtimeService,
    private readonly fcm: FcmService,
  ) {}

  async list(user: AuthenticatedUser, filter: NotificationFilter = 'all'): Promise<NotificationResponse[]> {
    const where: Prisma.NotificationRecipientWhereInput = {
      userId: user.id,
      ...(filter === 'unread' ? { readAt: null } : {}),
      ...(filter === 'important' ? { notification: { priority: { in: [NotificationPriority.CRITICAL, NotificationPriority.IMPORTANT] } } } : {}),
    };
    const recipients = await this.prisma.notificationRecipient.findMany({
      where,
      include: { notification: true, user: { include: { notificationPreferences: true } } },
      orderBy: { notification: { createdAt: 'desc' } },
      take: 200,
    });
    return recipients
      .filter((recipient) => recipient.user.notificationPreferences.find((item) => item.notificationType === recipient.notification.type)?.inAppEnabled ?? true)
      .map((recipient) => this.toResponse(recipient.notification, recipient.readAt));
  }

  async markRead(user: AuthenticatedUser, id: string): Promise<NotificationResponse> {
    const recipient = await this.prisma.notificationRecipient.findFirst({ where: { notificationId: id, userId: user.id }, include: { notification: true } });
    if (!recipient) throw new NotFoundException('Notification not found.');
    const updated = await this.prisma.notificationRecipient.update({ where: { id: recipient.id }, data: { readAt: recipient.readAt ?? new Date() }, include: { notification: true } });
    return this.toResponse(updated.notification, updated.readAt);
  }

  async markAllRead(user: AuthenticatedUser): Promise<{ updated: number }> {
    const result = await this.prisma.notificationRecipient.updateMany({ where: { userId: user.id, readAt: null }, data: { readAt: new Date() } });
    return { updated: result.count };
  }

  async registerDevice(user: AuthenticatedUser, dto: RegisterDeviceDto): Promise<void> {
    await this.prisma.deviceToken.updateMany({ where: { token: dto.token.trim(), userId: { not: user.id } }, data: { isActive: false } });
    await this.prisma.deviceToken.upsert({
      where: { userId_token: { userId: user.id, token: dto.token.trim() } },
      create: { userId: user.id, token: dto.token.trim(), platform: dto.platform, lastSeenAt: new Date() },
      update: { platform: dto.platform, isActive: true, lastSeenAt: new Date() },
    });
  }

  async unregisterDevice(user: AuthenticatedUser, token: string): Promise<void> {
    await this.prisma.deviceToken.updateMany({ where: { userId: user.id, token }, data: { isActive: false, lastSeenAt: new Date() } });
  }

  async preferences(user: AuthenticatedUser): Promise<NotificationPreferenceResponse[]> {
    const saved = await this.prisma.notificationPreference.findMany({ where: { userId: user.id } });
    return Object.values(NotificationType).map((type) => {
      const preference = saved.find((item) => item.notificationType === type);
      return { type, inAppEnabled: preference?.inAppEnabled ?? true, pushEnabled: preference?.pushEnabled ?? true };
    });
  }

  async updatePreference(user: AuthenticatedUser, type: NotificationType, dto: UpdatePreferenceDto): Promise<NotificationPreferenceResponse> {
    const preference = await this.prisma.notificationPreference.upsert({
      where: { userId_notificationType: { userId: user.id, notificationType: type } },
      create: { userId: user.id, notificationType: type, inAppEnabled: dto.inAppEnabled ?? true, pushEnabled: dto.pushEnabled ?? true },
      update: { ...(dto.inAppEnabled === undefined ? {} : { inAppEnabled: dto.inAppEnabled }), ...(dto.pushEnabled === undefined ? {} : { pushEnabled: dto.pushEnabled }) },
    });
    return { type: preference.notificationType, inAppEnabled: preference.inAppEnabled, pushEnabled: preference.pushEnabled };
  }

  async notifyStockMovement(input: { shopId: string; movementId: string; productName: string; packageCount: number; quantityKg: number; type: 'IN' | 'OUT' }): Promise<void> {
    await this.create({
      shopId: input.shopId,
      type: NotificationType.STOCK_MOVEMENT,
      priority: NotificationPriority.NORMAL,
      title: input.type === 'IN' ? 'စတော့အဝင် မှတ်တမ်းအသစ်' : 'စတော့အထွက် မှတ်တမ်းအသစ်',
      message: `${input.productName} ${input.packageCount} ထုပ် (${input.quantityKg} kg) ကို မှတ်တမ်းတင်ပြီးပါပြီ။`,
      data: { route: 'stock_movements', movementId: input.movementId, movementType: input.type },
      roles: [UserRole.BOSS],
    });
  }

  async notifyPriceChanged(input: { shopId: string; priceId: string; productId: string; packagingId: string; productName: string; weightKg: number }): Promise<void> {
    await this.create({
      shopId: input.shopId,
      type: NotificationType.PRICE_CHANGED,
      priority: NotificationPriority.IMPORTANT,
      title: 'နေ့စဉ်စျေးနှုန်း ပြောင်းလဲထားပါသည်',
      message: `${input.productName} ${input.weightKg} kg ထုပ်ပိုးမှုအတွက် ရောင်းစျေးအသစ် ရရှိပါပြီ။`,
      data: { route: 'prices', priceId: input.priceId, productId: input.productId, packagingId: input.packagingId },
      roles: [UserRole.STAFF],
    });
  }

  async evaluateLowStock(shopId: string, packagingId: string): Promise<void> {
    const packaging = await this.prisma.productPackaging.findFirst({
      where: { id: packagingId, product: { shopId } },
      include: { product: { select: { id: true, name: true, reorderLevelKg: true } } },
    });
    if (!packaging) return;
    const threshold = Number(packaging.reorderLevelKg) > 0 ? Number(packaging.reorderLevelKg) : Number(packaging.product.reorderLevelKg);
    const currentStockKg = Number(packaging.weightKg) * packaging.packageCount;
    const dedupeKey = `LOW_STOCK:${packaging.id}`;
    if (threshold <= 0 || currentStockKg > threshold) {
      await this.prisma.notification.updateMany({ where: { shopId, type: NotificationType.LOW_STOCK, dedupeKey, resolvedAt: null }, data: { resolvedAt: new Date(), dedupeKey: null } });
      return;
    }
    await this.create({
      shopId,
      type: NotificationType.LOW_STOCK,
      priority: currentStockKg <= 0 ? NotificationPriority.CRITICAL : NotificationPriority.IMPORTANT,
      title: currentStockKg <= 0 ? 'စတော့ပြတ်လပ်နေပါသည်' : 'လက်ကျန်နည်းနေပါသည်',
      message: `${packaging.product.name} ${Number(packaging.weightKg)} kg ထုပ်ပိုးမှု လက်ကျန် ${currentStockKg} kg ဖြစ်ပါသည်။`,
      data: { route: 'products', productId: packaging.product.id, packagingId: packaging.id },
      dedupeKey,
      roles: [UserRole.BOSS, UserRole.STAFF],
    });
  }

  private async create(input: CreateNotificationInput): Promise<void> {
    let notification: { id: string; type: NotificationType; priority: NotificationPriority; title: string; message: string; data: Prisma.JsonValue | null; createdAt: Date } | null = null;
    let recipients: Array<{ userId: string }> = [];
    try {
      const result = await this.prisma.$transaction(async (tx) => {
        if (input.dedupeKey) {
          const active = await tx.notification.findFirst({ where: { shopId: input.shopId, dedupeKey: input.dedupeKey, resolvedAt: null } });
          if (active) return { notification: null, recipients: [] };
        }
        const users = await tx.user.findMany({ where: { shopId: input.shopId, isActive: true, role: { in: input.roles } }, select: { id: true, role: true } });
        const preferences = await tx.notificationPreference.findMany({ where: { userId: { in: users.map((item) => item.id) }, notificationType: input.type } });
        const allowedUsers = users.filter((item) => {
          const preference = preferences.find((saved) => saved.userId === item.id);
          return preference == null || preference.inAppEnabled || preference.pushEnabled;
        });
        const created = await tx.notification.create({
          data: { shopId: input.shopId, type: input.type, priority: input.priority, title: input.title, message: input.message, data: input.data as Prisma.InputJsonValue | undefined, dedupeKey: input.dedupeKey },
        });
        if (allowedUsers.length > 0) {
          await tx.notificationRecipient.createMany({ data: allowedUsers.map((item) => ({ notificationId: created.id, userId: item.id })) });
        }
        return { notification: created, recipients: allowedUsers.map((item) => ({ userId: item.id })) };
      }, { isolationLevel: Prisma.TransactionIsolationLevel.Serializable });
      notification = result.notification;
      recipients = result.recipients;
    } catch (error: unknown) {
      if (error instanceof Prisma.PrismaClientKnownRequestError && (error.code === 'P2002' || error.code === 'P2034')) return;
      throw error;
    }
    if (!notification) return;
    for (const recipient of recipients) {
      this.realtime.publishUser(recipient.userId, 'notification.created', this.toRealtimePayload(notification));
      void this.fcm.sendToUser(recipient.userId, { title: notification.title, message: notification.message, data: this.pushData(notification) });
    }
  }

  private toResponse(notification: { id: string; type: NotificationType; priority: NotificationPriority; title: string; message: string; data: Prisma.JsonValue | null; createdAt: Date }, readAt: Date | null): NotificationResponse {
    return { id: notification.id, type: notification.type, priority: notification.priority, title: notification.title, message: notification.message, data: this.asRecord(notification.data), createdAt: notification.createdAt, readAt, isRead: readAt != null };
  }

  private toRealtimePayload(notification: { id: string; type: NotificationType; priority: NotificationPriority; title: string; message: string; data: Prisma.JsonValue | null; createdAt: Date }): Record<string, unknown> {
    return { id: notification.id, type: notification.type, priority: notification.priority, title: notification.title, message: notification.message, data: this.asRecord(notification.data), createdAt: notification.createdAt.toISOString(), isRead: false };
  }

  private pushData(notification: { id: string; type: NotificationType; data: Prisma.JsonValue | null }): Record<string, string> {
    const data = this.asRecord(notification.data);
    return { notificationId: notification.id, type: notification.type, route: typeof data.route === 'string' ? data.route : 'notifications' };
  }

  private asRecord(value: Prisma.JsonValue | null): Record<string, unknown> {
    return value != null && typeof value === 'object' && !Array.isArray(value) ? value as Record<string, unknown> : {};
  }
}
