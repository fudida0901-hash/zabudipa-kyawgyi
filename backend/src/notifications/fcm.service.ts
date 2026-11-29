import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createSign } from 'node:crypto';

import { PrismaService } from '../prisma/prisma.service';

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

interface AccessTokenResponse {
  access_token: string;
  expires_in: number;
}

@Injectable()
export class FcmService {
  private readonly logger = new Logger(FcmService.name);
  private accessToken: { value: string; expiresAt: number } | null = null;

  constructor(private readonly prisma: PrismaService, private readonly config: ConfigService) {}

  async sendToUser(userId: string, notification: { title: string; message: string; data: Record<string, string> }): Promise<void> {
    const account = this.serviceAccount();
    if (!account) return;

    const tokens = await this.prisma.deviceToken.findMany({ where: { userId, isActive: true }, select: { id: true, token: true } });
    if (tokens.length === 0) return;

    try {
      const token = await this.googleAccessToken(account);
      for (const device of tokens) {
        const response = await fetch(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
          method: 'POST',
          headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            message: {
              token: device.token,
              notification: { title: notification.title, body: notification.message },
              data: notification.data,
            },
          }),
        });
        if (response.ok) {
          await this.prisma.notificationRecipient.updateMany({
            where: { userId, notificationId: notification.data.notificationId },
            data: { pushSentAt: new Date() },
          });
        } else if (response.status === 404 || response.status === 400) {
          await this.prisma.deviceToken.update({ where: { id: device.id }, data: { isActive: false } });
        } else {
          this.logger.warn(`FCM delivery failed with status ${response.status}.`);
        }
      }
    } catch (error: unknown) {
      this.logger.warn(`FCM delivery skipped: ${error instanceof Error ? error.message : 'unknown error'}`);
    }
  }

  private serviceAccount(): ServiceAccount | null {
    const raw = this.config.get<string>('FCM_SERVICE_ACCOUNT_JSON');
    if (!raw) return null;
    try {
      const account = JSON.parse(raw) as Partial<ServiceAccount>;
      if (!account.project_id || !account.client_email || !account.private_key) throw new Error('FCM service account is incomplete.');
      return account as ServiceAccount;
    } catch (error: unknown) {
      this.logger.error(`FCM service account configuration is invalid: ${error instanceof Error ? error.message : 'invalid JSON'}`);
      return null;
    }
  }

  private async googleAccessToken(account: ServiceAccount): Promise<string> {
    if (this.accessToken && this.accessToken.expiresAt > Date.now() + 60_000) return this.accessToken.value;
    const now = Math.floor(Date.now() / 1000);
    const header = this.base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
    const payload = this.base64Url(JSON.stringify({
      iss: account.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    }));
    const unsigned = `${header}.${payload}`;
    const signer = createSign('RSA-SHA256');
    signer.update(unsigned);
    const signature = signer.sign(account.private_key, 'base64url');
    const response = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: `${unsigned}.${signature}` }),
    });
    if (!response.ok) throw new Error(`Google OAuth returned ${response.status}.`);
    const result = (await response.json()) as AccessTokenResponse;
    this.accessToken = { value: result.access_token, expiresAt: Date.now() + result.expires_in * 1000 };
    return result.access_token;
  }

  private base64Url(value: string): string {
    return Buffer.from(value).toString('base64url');
  }
}
