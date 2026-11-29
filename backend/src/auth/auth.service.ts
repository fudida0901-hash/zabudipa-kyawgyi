import { BadRequestException, ConflictException, ForbiddenException, Injectable, UnauthorizedException } from '@nestjs/common';
import { randomBytes } from 'node:crypto';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { Prisma, User, UserRole } from '@prisma/client';
import bcrypt from 'bcryptjs';
import type { StringValue } from 'ms';

import { PrismaService } from '../prisma/prisma.service';
import { AuthResponse, AuthenticatedUser, PublicUser, RegistrationCodeResponse } from './auth.types';
import { GenerateRegistrationCodeDto } from './dto/generate-registration-code.dto';
import { LoginDto } from './dto/login.dto';
import { RegisterBossDto } from './dto/register-boss.dto';
import { UsersService } from './users.service';
import { PRODUCT_CATALOG } from '../products/product-catalog';

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly usersService: UsersService,
    private readonly config: ConfigService,
    private readonly jwtService: JwtService,
  ) {}

  async generateRegistrationCode(admin: AuthenticatedUser, dto: GenerateRegistrationCodeDto): Promise<RegistrationCodeResponse> {
    if (admin.role !== UserRole.SYSTEM_ADMIN) {
      throw new ForbiddenException('Only a system administrator can generate Boss registration codes.');
    }

    const rawCode = `ZK-BOSS-${randomBytes(32).toString('base64url')}`;
    const expiresAt = new Date(Date.now() + (dto.expiresInMinutes ?? 15) * 60 * 1000);
    const codeHash = await this.hashPassword(rawCode);

    await this.prisma.$transaction(
      async (tx) => {
        await tx.$executeRaw`SELECT pg_advisory_xact_lock(7421905)`;
        const existingBoss = await tx.user.findFirst({ where: { role: UserRole.BOSS } });
        if (existingBoss) throw new ConflictException('The Boss account already exists; no registration code was created.');
        const activeCode = await tx.registrationCode.findFirst({ where: { usedAt: null, expiresAt: { gt: new Date() } } });
        if (activeCode) throw new ConflictException('An active Boss registration code already exists.');
        await tx.registrationCode.create({ data: { codeHash, expiresAt, issuedById: admin.id } });
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    );

    // This is returned only from an authenticated SYSTEM_ADMIN endpoint. It is
    // never included in public responses, registration responses, or logs.
    return { code: rawCode, expiresAt };
  }

  async registerBoss(dto: RegisterBossDto): Promise<AuthResponse> {
    this.assertMatchingPasswords(dto.password, dto.confirmPassword);
    const passwordHash = await this.hashPassword(dto.password);
    const username = dto.username.trim().toLowerCase();

    try {
      const user = await this.prisma.$transaction(
        async (tx) => {
          const existingBoss = await tx.user.findFirst({ where: { role: UserRole.BOSS } });
          if (existingBoss) throw new ConflictException('The initial Boss account already exists.');

          const activeCodes = await tx.registrationCode.findMany({ where: { usedAt: null, expiresAt: { gt: new Date() } } });
          const matchingCode = await this.findMatchingCode(dto.registrationCode, activeCodes);
          if (!matchingCode) throw new UnauthorizedException('The registration code is invalid or expired.');

          const codeClaim = await tx.registrationCode.updateMany({
            where: { id: matchingCode.id, usedAt: null, expiresAt: { gt: new Date() } },
            data: { usedAt: new Date() },
          });
          if (codeClaim.count !== 1) throw new ConflictException('The registration code has already been used.');

          const shop = await tx.shop.create({ data: { name: dto.shopName.trim() } });
          const user = await tx.user.create({
            data: {
              shopId: shop.id,
              fullName: dto.fullName.trim(),
              phone: dto.phone.trim(),
              username,
              passwordHash,
              role: UserRole.BOSS,
            },
          });
          for (const catalogProduct of PRODUCT_CATALOG) {
            await tx.product.create({
              data: {
                shopId: shop.id,
                sku: catalogProduct.sku,
                name: catalogProduct.name,
                packaging: { create: catalogProduct.packageWeightsKg.map((weightKg) => ({ weightKg })) },
              },
            });
          }
          return user;
        },
        { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
      );

      return this.createAuthResponse(user);
    } catch (error: unknown) {
      if (error instanceof ConflictException || error instanceof UnauthorizedException) throw error;
      if (this.isUniqueConstraintError(error) || this.isSerializationConflict(error)) {
        throw new ConflictException('The Boss account or registration code was claimed by another request.');
      }
      throw error;
    }
  }

  async login(dto: LoginDto): Promise<AuthResponse> {
    const user = await this.usersService.findByUsername(dto.username);
    if (!user || !user.isActive || !(await bcrypt.compare(dto.password, user.passwordHash))) {
      throw new UnauthorizedException('Username or password is incorrect.');
    }
    return this.createAuthResponse(user);
  }

  async getMe(user: AuthenticatedUser): Promise<PublicUser> {
    const current = await this.prisma.user.findUnique({ where: { id: user.id } });
    if (!current || !current.isActive) throw new UnauthorizedException('Your account is inactive or no longer exists.');
    return this.usersService.toPublicUser(current);
  }

  private async createAuthResponse(user: User): Promise<AuthResponse> {
    return {
      accessToken: await this.jwtService.signAsync({ sub: user.id }, {
        secret: this.config.getOrThrow<string>('JWT_SECRET'),
        expiresIn: (this.config.get<string>('JWT_EXPIRES_IN') ?? '15m') as StringValue,
      }),
      user: this.usersService.toPublicUser(user),
    };
  }

  private async findMatchingCode(rawCode: string, codes: Array<{ id: string; codeHash: string }>): Promise<{ id: string; codeHash: string } | undefined> {
    for (const code of codes) {
      if (await bcrypt.compare(rawCode, code.codeHash)) return code;
    }
    return undefined;
  }

  private async hashPassword(password: string): Promise<string> {
    return bcrypt.hash(password, Number(this.config.get('BCRYPT_ROUNDS') ?? 12));
  }

  private assertMatchingPasswords(password: string, confirmPassword: string): void {
    if (password !== confirmPassword) throw new BadRequestException('Passwords do not match.');
  }

  private isUniqueConstraintError(error: unknown): boolean {
    return error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002';
  }

  private isSerializationConflict(error: unknown): boolean {
    return error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2034';
  }
}
