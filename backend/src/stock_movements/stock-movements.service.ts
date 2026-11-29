import { BadRequestException, ConflictException, Injectable, NotFoundException, Optional } from '@nestjs/common';
import { Prisma, StockMovementType, StockOutType } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { PrismaService } from '../prisma/prisma.service';
import { CreateStockMovementDto } from './dto/create-stock-movement.dto';
import { StockMovementResponse } from './stock-movements.types';
import { RealtimeService } from '../realtime/realtime.service';
import { NotificationsService } from '../notifications/notifications.service';

type MovementWithRelations = Prisma.StockMovementGetPayload<{
  include: {
    product: { select: { id: true; name: true; sku: true } };
    packaging: { select: { id: true; weightKg: true; sellingPricePerKg: true } };
    createdBy: { select: { id: true; fullName: true } };
  };
}>;

@Injectable()
export class StockMovementsService {
  private readonly realtime: RealtimeService;
  private readonly notifications: NotificationsService | null;

  constructor(private readonly prisma: PrismaService, @Optional() realtime?: RealtimeService, @Optional() notifications?: NotificationsService) {
    this.realtime = realtime ?? new RealtimeService();
    this.notifications = notifications ?? null;
  }

  async list(user: AuthenticatedUser, type?: StockMovementType): Promise<StockMovementResponse[]> {
    const shopId = this.requireShop(user);
    const movements = await this.prisma.stockMovement.findMany({
      where: { shopId, ...(type ? { type } : {}) },
      include: {
        product: { select: { id: true, name: true, sku: true } },
        packaging: { select: { id: true, weightKg: true, sellingPricePerKg: true } },
        createdBy: { select: { id: true, fullName: true } },
      },
      orderBy: [{ transactionDate: 'desc' }, { createdAt: 'desc' }],
      take: 100,
    });
    return movements.map((movement) => this.toResponse(movement));
  }

  async create(user: AuthenticatedUser, dto: CreateStockMovementDto): Promise<StockMovementResponse> {
    const shopId = this.requireShop(user);
    if (dto.type === StockMovementType.IN && dto.stockOutType) {
      throw new BadRequestException('Stock-in transactions cannot have a stock-out type.');
    }
    if (dto.type === StockMovementType.OUT && !dto.stockOutType) {
      throw new BadRequestException('Select a stock-out type.');
    }
    if (dto.type === StockMovementType.OUT && dto.stockOutType !== StockOutType.SALE && !dto.note?.trim()) {
      throw new BadRequestException('A remark is required for non-sale stock-out adjustments.');
    }

    for (let attempt = 0; attempt < 3; attempt += 1) {
      try {
        const result = await this.prisma.$transaction(
          async (tx) => {
            const existing = await tx.stockMovement.findFirst({
              where: { createdById: user.id, idempotencyKey: dto.idempotencyKey },
              include: this.movementInclude(),
            });
            if (existing) return this.toResponse(existing);

            const product = await tx.product.findFirst({ where: { id: dto.productId, shopId, isActive: true } });
            if (!product) throw new NotFoundException('Product not found or inactive.');
            const transactionDate = this.parseDate(dto.transactionDate);
            const packaging = await tx.productPackaging.findFirst({
              where: { id: dto.packagingId, productId: product.id, isActive: true },
              include: {
                dailyPrices: {
                  where: { effectiveDate: { lte: transactionDate } },
                  orderBy: [{ effectiveDate: 'desc' }, { createdAt: 'desc' }, { id: 'desc' }],
                  take: 1,
                },
              },
            });
            if (!packaging) throw new BadRequestException('The packaging size is invalid for this product.');

            const quantityKg = new Prisma.Decimal(packaging.weightKg).mul(dto.packageCount);
            let amount: Prisma.Decimal | null = null;
            if (dto.type === StockMovementType.OUT) {
              const updatedPackaging = await tx.productPackaging.updateMany({ where: { id: packaging.id, packageCount: { gte: dto.packageCount } }, data: { packageCount: { decrement: dto.packageCount } } });
              if (updatedPackaging.count !== 1) throw new ConflictException('Not enough available packages for this stock-out.');
              if (dto.stockOutType === StockOutType.SALE) {
                const approvedPrice = packaging.dailyPrices[0]?.sellingPricePerKg;
                if (approvedPrice == null || new Prisma.Decimal(approvedPrice).lte(0)) throw new BadRequestException('A valid selling price is not configured for this packaging size and date.');
                // Daily prices are configured for the selected packaging size.
                // A 50,000 MMK price for a 50 kg package therefore applies once
                // per package, not once per kilogram.
                amount = new Prisma.Decimal(approvedPrice).mul(dto.packageCount);
              }
              await tx.product.update({ where: { id: product.id }, data: { packageCount: { decrement: dto.packageCount }, currentStockKg: { decrement: quantityKg } } });
            } else {
              await tx.productPackaging.update({ where: { id: packaging.id }, data: { packageCount: { increment: dto.packageCount } } });
              await tx.product.update({ where: { id: product.id }, data: { packageCount: { increment: dto.packageCount }, currentStockKg: { increment: quantityKg } } });
            }

            const movement = await tx.stockMovement.create({
              data: {
                shopId,
                productId: product.id,
                packagingId: packaging.id,
                type: dto.type,
                stockOutType: dto.type === StockMovementType.OUT ? dto.stockOutType : null,
                quantityKg,
                packageCount: dto.packageCount,
                transactionDate,
                unitPricePerKg: amount == null ? null : packaging.dailyPrices[0]!.sellingPricePerKg,
                amount,
                idempotencyKey: dto.idempotencyKey,
                note: dto.note?.trim() || null,
                createdById: user.id,
              },
              include: this.movementInclude(),
            });

            if (dto.type === StockMovementType.OUT && dto.stockOutType === StockOutType.SALE && amount != null) {
              await tx.sale.create({
                data: {
                  shopId,
                  totalAmount: amount,
                  transactionDate,
                  createdById: user.id,
                  items: { create: { productId: product.id, quantityKg, amount } },
                },
              });
            }
            return this.toResponse(movement);
          },
          { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
        );
        this.realtime.publishShop(shopId, 'stock.changed', {
          movement: result,
          occurredAt: new Date().toISOString(),
        });
        if (this.notifications) {
          void this.notifications.notifyStockMovement({
            shopId,
            movementId: result.id,
            productName: result.product.name,
            packageCount: result.packageCount,
            quantityKg: result.quantityKg,
            type: result.type,
          });
          void this.notifications.evaluateLowStock(shopId, result.packaging.id);
        }
        return result;
      } catch (error: unknown) {
        if (this.isSerializationConflict(error) && attempt < 2) continue;
        if (this.isUniqueConstraintError(error)) {
          const existing = await this.prisma.stockMovement.findFirst({ where: { createdById: user.id, idempotencyKey: dto.idempotencyKey }, include: this.movementInclude() });
          if (existing) return this.toResponse(existing);
        }
        throw error;
      }
    }
    throw new ConflictException('The stock movement could not be completed safely.');
  }

  private movementInclude() {
    return {
      product: { select: { id: true, name: true, sku: true } },
      packaging: { select: { id: true, weightKg: true, sellingPricePerKg: true } },
      createdBy: { select: { id: true, fullName: true } },
    } as const;
  }

  private toResponse(movement: MovementWithRelations): StockMovementResponse {
    if (!movement.packaging) throw new ConflictException('This movement has no packaging configuration.');
    return {
      id: movement.id,
      type: movement.type,
      stockOutType: movement.stockOutType,
      transactionDate: movement.transactionDate.toISOString().slice(0, 10),
      product: movement.product,
      packaging: { id: movement.packaging.id, weightKg: Number(movement.packaging.weightKg) },
      packageCount: movement.packageCount,
      quantityKg: Number(movement.quantityKg),
      sellingPricePerKg: movement.unitPricePerKg == null ? null : Number(movement.unitPricePerKg),
      amount: movement.amount == null ? null : Number(movement.amount),
      note: movement.note,
      createdBy: movement.createdBy,
      createdAt: movement.createdAt,
    };
  }

  private parseDate(value: string): Date {
    const date = new Date(`${value}T00:00:00.000Z`);
    if (Number.isNaN(date.getTime())) throw new BadRequestException('Transaction date is invalid.');
    return date;
  }

  private requireShop(user: AuthenticatedUser): string {
    if (!user.shopId) throw new ConflictException('Your account is not linked to a shop.');
    return user.shopId;
  }

  private isSerializationConflict(error: unknown): boolean {
    return error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2034';
  }

  private isUniqueConstraintError(error: unknown): boolean {
    return error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002';
  }
}
