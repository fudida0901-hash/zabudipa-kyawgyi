import { Injectable } from '@nestjs/common';
import { User } from '@prisma/client';

import { PrismaService } from '../prisma/prisma.service';
import { AuthenticatedUser, PublicUser } from './auth.types';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async findByUsername(username: string): Promise<User | null> {
    return this.prisma.user.findUnique({ where: { username: username.trim().toLowerCase() } });
  }

  async findActiveById(id: string): Promise<AuthenticatedUser | null> {
    const user = await this.prisma.user.findUnique({ where: { id } });
    if (!user || !user.isActive) return null;
    return this.toAuthenticatedUser(user);
  }

  toPublicUser(user: User): PublicUser {
    return {
      id: user.id,
      shopId: user.shopId,
      fullName: user.fullName,
      phone: user.phone,
      username: user.username,
      role: user.role,
      isActive: user.isActive,
      createdAt: user.createdAt,
    };
  }

  toAuthenticatedUser(user: User): AuthenticatedUser {
    return {
      id: user.id,
      shopId: user.shopId,
      fullName: user.fullName,
      phone: user.phone,
      username: user.username,
      role: user.role,
      isActive: user.isActive,
    };
  }
}
