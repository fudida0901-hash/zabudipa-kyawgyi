import { BadRequestException, ConflictException, Injectable, NotFoundException, Optional } from '@nestjs/common';
import { Prisma, UserRole } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { PrismaService } from '../prisma/prisma.service';
import { ProductsService } from '../products/products.service';
import { CreateDailyPriceDto } from './dto/create-daily-price.dto';
import { PriceEventsService } from './price-events.service';
import { PriceConfigurationResponse, PriceHistoryResponse, PriceSnapshotResponse } from './prices.types';
import { RealtimeService } from '../realtime/realtime.service';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class PricesService {
  private readonly realtime: RealtimeService;
  private readonly notifications: NotificationsService | null;

  constructor(
    private readonly prisma: PrismaService,
    private readonly productsService: ProductsService,
    private readonly events: PriceEventsService,
    @Optional() realtime?: RealtimeService,
    @Optional() notifications?: NotificationsService,
  ) {
    this.realtime = realtime ?? new RealtimeService();
    this.notifications = notifications ?? null;
  }

  async list(user: AuthenticatedUser, effectiveDate?: string): Promise<PriceConfigurationResponse[]> {
    const shopId = this.requireShop(user);
    const selectedDate = this.parseDate(effectiveDate ?? this.formatDate(new Date()), 'Price date is invalid.');
    await this.productsService.list(user);

    const configurations = await this.prisma.productPackaging.findMany({
      where: {
        product: { shopId, ...(user.role === UserRole.STAFF ? { isActive: true } : {}) },
        ...(user.role === UserRole.STAFF ? { isActive: true } : {}),
      },
      include: {
        product: { select: { id: true, name: true, sku: true } },
        dailyPrices: {
          where: { effectiveDate: { lte: selectedDate } },
          orderBy: [{ effectiveDate: 'desc' }, { createdAt: 'desc' }, { id: 'desc' }],
          take: 2,
          include: { changedBy: { select: { id: true, fullName: true } } },
        },
      },
      orderBy: [{ product: { sku: 'asc' } }, { weightKg: 'asc' }],
    });

    return configurations.map((configuration) => {
      const canViewPurchasePrice = user.role === UserRole.BOSS;
      const current = configuration.dailyPrices[0] ? this.toSnapshot(configuration.dailyPrices[0], canViewPurchasePrice) : null;
      const previous = configuration.dailyPrices[1] ? this.toSnapshot(configuration.dailyPrices[1], canViewPurchasePrice) : null;
      return {
        product: configuration.product,
        packaging: { id: configuration.id, weightKg: Number(configuration.weightKg) },
        current,
        previous,
        sellingPriceMovement: current && previous ? current.sellingPricePerKg - previous.sellingPricePerKg : null,
      };
    });
  }

  async history(user: AuthenticatedUser, productId?: string, packagingId?: string): Promise<PriceHistoryResponse[]> {
    const shopId = this.requireShop(user);
    const snapshots = await this.prisma.dailyPrice.findMany({
      where: {
        shopId,
        ...(productId ? { productId } : {}),
        ...(packagingId ? { packagingId } : {}),
      },
      include: {
        product: { select: { id: true, name: true, sku: true } },
        packaging: { select: { id: true, weightKg: true } },
        changedBy: { select: { id: true, fullName: true } },
      },
      orderBy: [{ effectiveDate: 'desc' }, { createdAt: 'desc' }],
      take: 300,
    });
    return snapshots.map((snapshot) => ({
      ...this.toSnapshot(snapshot),
      product: snapshot.product,
      packaging: { id: snapshot.packaging.id, weightKg: Number(snapshot.packaging.weightKg) },
    }));
  }

  async create(user: AuthenticatedUser, dto: CreateDailyPriceDto): Promise<PriceConfigurationResponse> {
    const shopId = this.requireShop(user);
    const effectiveDate = this.parseDate(dto.effectiveDate, 'Effective date is invalid.');
    if (dto.sellingPricePerKg <= 0) throw new BadRequestException('Selling price must be greater than zero.');

    const created = await this.prisma.$transaction(async (tx) => {
      const packaging = await tx.productPackaging.findFirst({
        where: { id: dto.packagingId, productId: dto.productId, product: { shopId, isActive: true }, isActive: true },
        include: { product: { select: { id: true, name: true, sku: true } } },
      });
      if (!packaging) throw new NotFoundException('Product or packaging configuration not found.');

      return tx.dailyPrice.create({
        data: {
          shopId,
          productId: dto.productId,
          packagingId: dto.packagingId,
          effectiveDate,
          purchasePricePerKg: new Prisma.Decimal(dto.purchasePricePerKg),
          sellingPricePerKg: new Prisma.Decimal(dto.sellingPricePerKg),
          changedById: user.id,
        },
        include: {
          product: { select: { id: true, name: true, sku: true } },
          packaging: { select: { id: true, weightKg: true } },
          changedBy: { select: { id: true, fullName: true } },
        },
      });
    }, { isolationLevel: Prisma.TransactionIsolationLevel.Serializable });

    this.events.publish({ shopId, priceId: created.id, effectiveDate: this.formatDate(created.effectiveDate) });
    this.realtime.publishShop(shopId, 'price.changed', {
      priceId: created.id,
      productId: created.productId,
      packagingId: created.packagingId,
      effectiveDate: this.formatDate(created.effectiveDate),
      occurredAt: new Date().toISOString(),
    });
    if (this.notifications) {
      void this.notifications.notifyPriceChanged({
        shopId,
        priceId: created.id,
        productId: created.productId,
        packagingId: created.packagingId,
        productName: created.product.name,
        weightKg: Number(created.packaging.weightKg),
      });
    }
    const configurations = await this.list(user, this.formatDate(created.effectiveDate));
    const result = configurations.find((item) => item.packaging.id === created.packagingId);
    if (!result) throw new ConflictException('The saved price could not be loaded.');
    return result;
  }

  private toSnapshot(snapshot: {
    id: string;
    effectiveDate: Date;
    purchasePricePerKg: Prisma.Decimal;
    sellingPricePerKg: Prisma.Decimal;
    changedBy: { id: string; fullName: string };
    createdAt: Date;
  }, includePurchasePrice = true): PriceSnapshotResponse {
    return {
      id: snapshot.id,
      effectiveDate: this.formatDate(snapshot.effectiveDate),
      purchasePricePerKg: includePurchasePrice ? Number(snapshot.purchasePricePerKg) : null,
      sellingPricePerKg: Number(snapshot.sellingPricePerKg),
      changedBy: snapshot.changedBy,
      createdAt: snapshot.createdAt,
    };
  }

  private parseDate(value: string, message: string): Date {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) throw new BadRequestException(message);
    const date = new Date(`${value}T00:00:00.000Z`);
    if (Number.isNaN(date.getTime()) || this.formatDate(date) !== value) throw new BadRequestException(message);
    return date;
  }

  private formatDate(value: Date): string {
    return value.toISOString().slice(0, 10);
  }

  private requireShop(user: AuthenticatedUser): string {
    if (!user.shopId) throw new ConflictException('Your account is not linked to a shop.');
    return user.shopId;
  }
}
