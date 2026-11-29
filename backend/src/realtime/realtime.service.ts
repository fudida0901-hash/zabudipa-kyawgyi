import { Injectable, Logger } from '@nestjs/common';
import type { Server } from 'socket.io';

@Injectable()
export class RealtimeService {
  private readonly logger = new Logger(RealtimeService.name);
  private server: Server | null = null;

  attachServer(server: Server): void {
    this.server = server;
  }

  publishShop(shopId: string, event: string, payload: unknown): void {
    if (!this.server) {
      this.logger.debug(`Realtime event skipped before gateway startup: ${event}`);
      return;
    }
    this.server.to(this.shopRoom(shopId)).emit(event, payload);
  }

  publishUser(userId: string, event: string, payload: unknown): void {
    if (!this.server) {
      this.logger.debug(`Realtime event skipped before gateway startup: ${event}`);
      return;
    }
    this.server.to(this.userRoom(userId)).emit(event, payload);
  }

  shopRoom(shopId: string): string {
    return `shop:${shopId}`;
  }

  userRoom(userId: string): string {
    return `user:${userId}`;
  }
}
