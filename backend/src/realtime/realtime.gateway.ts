import { Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import {
  ConnectedSocket,
  OnGatewayConnection,
  OnGatewayDisconnect,
  OnGatewayInit,
  WebSocketGateway,
} from '@nestjs/websockets';
import type { Socket, Server } from 'socket.io';

import { UsersService } from '../auth/users.service';
import { RealtimeService } from './realtime.service';

type SocketToken = { sub: string };

@WebSocketGateway({
  namespace: '/realtime',
  cors: { origin: true, credentials: true },
})
export class RealtimeGateway implements OnGatewayInit, OnGatewayConnection, OnGatewayDisconnect {
  private readonly logger = new Logger(RealtimeGateway.name);

  constructor(
    private readonly jwt: JwtService,
    private readonly config: ConfigService,
    private readonly users: UsersService,
    private readonly realtime: RealtimeService,
  ) {}

  afterInit(server: Server): void {
    this.realtime.attachServer(server);
  }

  async handleConnection(@ConnectedSocket() client: Socket): Promise<void> {
    try {
      const token = this.tokenFrom(client);
      const payload = await this.jwt.verifyAsync<SocketToken>(token, {
        secret: this.config.getOrThrow<string>('JWT_SECRET'),
      });
      if (!payload.sub) throw new Error('Token subject is missing.');
      const user = await this.users.findActiveById(payload.sub);
      if (!user?.shopId) throw new Error('User is inactive or has no shop.');

      client.data.user = user;
      await client.join(this.realtime.shopRoom(user.shopId));
      await client.join(this.realtime.userRoom(user.id));
    } catch (error: unknown) {
      this.logger.debug(`Rejected realtime connection: ${error instanceof Error ? error.message : 'invalid credentials'}`);
      client.disconnect(true);
    }
  }

  handleDisconnect(_client: Socket): void {
    // Socket.IO removes the client from rooms automatically.
  }

  private tokenFrom(client: Socket): string {
    const authToken = client.handshake.auth?.token;
    if (typeof authToken === 'string' && authToken.trim()) return authToken.trim();

    const authorization = client.handshake.headers.authorization;
    if (typeof authorization === 'string' && authorization.startsWith('Bearer ')) {
      return authorization.substring('Bearer '.length).trim();
    }
    throw new Error('Realtime authentication token is missing.');
  }
}
