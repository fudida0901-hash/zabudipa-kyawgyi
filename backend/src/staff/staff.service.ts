import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma, User, UserRole } from '@prisma/client';
import bcrypt from 'bcryptjs';

import { PrismaService } from '../prisma/prisma.service';
import { AuthenticatedUser, PublicUser } from '../auth/auth.types';
import { CreateStaffDto } from '../auth/dto/create-staff.dto';
import { UpdateStaffStatusDto } from '../auth/dto/update-staff-status.dto';
import { UpdateStaffDto } from '../auth/dto/update-staff.dto';
import { UsersService } from '../auth/users.service';
import { StockMovementType } from '@prisma/client';
import { StaffActivityResponse } from './staff.types';

@Injectable()
export class StaffService {
  constructor(private readonly prisma: PrismaService, private readonly usersService: UsersService) {}

  async list(boss: AuthenticatedUser): Promise<PublicUser[]> {
    const staff = await this.prisma.user.findMany({ where: { shopId: boss.shopId, role: UserRole.STAFF }, orderBy: { createdAt: 'asc' } });
    return staff.map((member) => this.usersService.toPublicUser(member));
  }

  async findOne(boss: AuthenticatedUser, id: string): Promise<PublicUser> {
    const staff = await this.findStaffInBossShop(boss, id);
    return this.usersService.toPublicUser(staff);
  }

  async create(boss: AuthenticatedUser, dto: CreateStaffDto): Promise<PublicUser> {
    if (dto.password !== dto.confirmPassword) throw new BadRequestException('Passwords do not match.');
    if (!boss.shopId) throw new ConflictException('Boss account is not linked to a shop.');

    try {
      const staff = await this.prisma.user.create({
        data: {
          shopId: boss.shopId,
          fullName: dto.fullName.trim(),
          phone: dto.phone.trim(),
          username: dto.username.trim().toLowerCase(),
          passwordHash: await bcrypt.hash(dto.password, 12),
          role: UserRole.STAFF,
        },
      });
      return this.usersService.toPublicUser(staff);
    } catch (error: unknown) {
      if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
        throw new ConflictException('Username is already in use.');
      }
      throw error;
    }
  }

  async updateStatus(boss: AuthenticatedUser, id: string, dto: UpdateStaffStatusDto): Promise<PublicUser> {
    await this.findStaffInBossShop(boss, id);
    const updated = await this.prisma.user.update({ where: { id }, data: { isActive: dto.isActive } });
    return this.usersService.toPublicUser(updated);
  }

  async update(boss: AuthenticatedUser, id: string, dto: UpdateStaffDto): Promise<PublicUser> {
    await this.findStaffInBossShop(boss, id);
    try {
      const updated = await this.prisma.user.update({ where: { id }, data: { fullName: dto.fullName.trim(), phone: dto.phone.trim() } });
      return this.usersService.toPublicUser(updated);
    } catch (error: unknown) {
      if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2025') throw new NotFoundException('Staff account not found.');
      throw error;
    }
  }

  async activity(boss: AuthenticatedUser, id: string): Promise<StaffActivityResponse[]> {
    await this.findStaffInBossShop(boss, id);
    const movements = await this.prisma.stockMovement.findMany({
      where: { shopId: boss.shopId!, createdById: id },
      include: {
        product: { select: { name: true } },
        packaging: { select: { weightKg: true } },
        createdBy: { select: { fullName: true } },
      },
      orderBy: [{ transactionDate: 'desc' }, { createdAt: 'desc' }],
      take: 300,
    });
    return movements.map((movement) => ({
      id: movement.id,
      transactionDate: movement.transactionDate.toISOString().slice(0, 10),
      createdAt: movement.createdAt,
      type: movement.type === StockMovementType.IN ? 'STOCK_IN' : 'STOCK_OUT',
      stockOutType: movement.stockOutType,
      productName: movement.product.name,
      packagingWeightKg: movement.packaging ? Number(movement.packaging.weightKg) : null,
      packageCount: movement.packageCount,
      quantityKg: Number(movement.quantityKg),
      amount: movement.amount == null ? null : Number(movement.amount),
      staffName: movement.createdBy.fullName,
    }));
  }

  private async findStaffInBossShop(boss: AuthenticatedUser, id: string): Promise<User> {
    const staff = await this.prisma.user.findFirst({ where: { id, shopId: boss.shopId, role: UserRole.STAFF } });
    if (!staff) throw new NotFoundException('Staff account not found.');
    return staff;
  }
}
