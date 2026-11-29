import { ForbiddenException, ConflictException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { UserRole } from '@prisma/client';
import bcrypt from 'bcryptjs';

import { AuthService } from './auth.service';
import { AuthenticatedUser } from './auth.types';

const systemAdmin: AuthenticatedUser = {
  id: 'admin-1',
  shopId: null,
  fullName: 'System Administrator',
  phone: '09123456789',
  username: 'system-admin',
  role: UserRole.SYSTEM_ADMIN,
  isActive: true,
};

const staff: AuthenticatedUser = { ...systemAdmin, id: 'staff-1', role: UserRole.STAFF };

describe('AuthService registration codes', () => {
  const config = { get: jest.fn().mockReturnValue(10), getOrThrow: jest.fn().mockReturnValue('test-secret') } as unknown as ConfigService;
  const users = { toPublicUser: jest.fn() } as never;
  const jwt = { signAsync: jest.fn().mockResolvedValue('token') } as never;

  it('rejects issuance by non-system-admin users before touching the database', async () => {
    const prisma = { $transaction: jest.fn() };
    const service = new AuthService(prisma as never, users, config, jwt);

    await expect(service.generateRegistrationCode(staff, {})).rejects.toBeInstanceOf(ForbiddenException);
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('stores only a bcrypt hash and defaults expiry to 15 minutes', async () => {
    const create = jest.fn();
    const tx = {
      $executeRaw: jest.fn(),
      user: { findFirst: jest.fn().mockResolvedValue(null) },
      registrationCode: {
        findFirst: jest.fn().mockResolvedValue(null),
        create,
      },
    };
    const prisma = { $transaction: jest.fn(async (callback: (client: typeof tx) => Promise<void>) => callback(tx)) };
    const service = new AuthService(prisma as never, users, config, jwt);
    const before = Date.now();

    const result = await service.generateRegistrationCode(systemAdmin, {});

    expect(result.code).toMatch(/^ZK-BOSS-[A-Za-z0-9_-]+$/);
    expect(result).not.toHaveProperty('codeHash');
    expect(result.expiresAt.getTime()).toBeGreaterThanOrEqual(before + 15 * 60 * 1000 - 1000);
    expect(result.expiresAt.getTime()).toBeLessThanOrEqual(Date.now() + 15 * 60 * 1000 + 1000);
    const data = create.mock.calls[0][0].data as { codeHash: string; expiresAt: Date; issuedById: string };
    expect(data.issuedById).toBe(systemAdmin.id);
    expect(data.codeHash).not.toBe(result.code);
    await expect(bcrypt.compare(result.code, data.codeHash)).resolves.toBe(true);
  });

  it('refuses to create a second active code', async () => {
    const tx = {
      $executeRaw: jest.fn(),
      user: { findFirst: jest.fn().mockResolvedValue(null) },
      registrationCode: {
        findFirst: jest.fn().mockResolvedValue({ id: 'active-code' }),
        create: jest.fn(),
      },
    };
    const prisma = { $transaction: jest.fn(async (callback: (client: typeof tx) => Promise<void>) => callback(tx)) };
    const service = new AuthService(prisma as never, users, config, jwt);

    await expect(service.generateRegistrationCode(systemAdmin, {})).rejects.toBeInstanceOf(ConflictException);
    expect(tx.registrationCode.create).not.toHaveBeenCalled();
  });

  it('treats a failed conditional update as a concurrent code claim', async () => {
    const tx = {
      user: { findFirst: jest.fn().mockResolvedValue(null) },
      registrationCode: {
        findMany: jest.fn().mockResolvedValue([{ id: 'code-1', codeHash: bcrypt.hashSync('valid-code', 4) }]),
        updateMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
    };
    const prisma = { $transaction: jest.fn(async (callback: (client: typeof tx) => Promise<unknown>) => callback(tx)) };
    const service = new AuthService(prisma as never, users, config, jwt);

    await expect(service.registerBoss({
      shopName: 'Shop',
      fullName: 'Boss',
      phone: '09123456789',
      username: 'boss',
      password: 'password123',
      confirmPassword: 'password123',
      registrationCode: 'valid-code',
    })).rejects.toBeInstanceOf(ConflictException);
    expect(tx.registrationCode.updateMany).toHaveBeenCalledWith({
      where: { id: 'code-1', usedAt: null, expiresAt: { gt: expect.any(Date) } },
      data: { usedAt: expect.any(Date) },
    });
  });
});
