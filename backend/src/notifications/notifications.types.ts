import { NotificationPriority, NotificationType } from '@prisma/client';

export type NotificationFilter = 'all' | 'unread' | 'important';

export interface NotificationResponse {
  id: string;
  type: NotificationType;
  priority: NotificationPriority;
  title: string;
  message: string;
  data: Record<string, unknown>;
  createdAt: Date;
  readAt: Date | null;
  isRead: boolean;
}

export interface NotificationPreferenceResponse {
  type: NotificationType;
  inAppEnabled: boolean;
  pushEnabled: boolean;
}
