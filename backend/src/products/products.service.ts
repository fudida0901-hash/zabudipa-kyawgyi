import { ConflictException, Injectable, NotFoundException, Optional } from '@nestjs/common';
import { Prisma, Product } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { PrismaService } from '../prisma/prisma.service';
import { PRODUCT_CATALOG, PRODUCT_SKUS } from './product-catalog';
import { UpdateProductPackagingDto } from './dto/update-product-packaging.dto';
import { UpdateProductDto } from './dto/update-product.dto';
import { ProductResponse } from './product.types';
import { NotificationsService } from '../notifications/notifications.service';

type ProductWithPackaging = Prisma.ProductGetPayload<{
  include: { packaging: { include: { dailyPrices: true } } };
}>;

@Injectable()
export class ProductsService {
  constructor(private readonly prisma: PrismaService, @Optional() private readonly notifications?: NotificationsService) {}

  async list(user: AuthenticatedUser, search?: string, effectiveDate?: string): Promise<ProductResponse[]> {
    const shopId = this.requireShop(user);
    await this.ensureCatalog(shopId);
    const priceDate = effectiveDate ? this.parseDate(effectiveDate) : undefined;
    const normalizedSearch = search?.trim();
    const products = await this.prisma.product.findMany({
      where: {
        shopId,
        sku: { in: PRODUCT_SKUS },
        ...(user.role === 'STAFF' ? { isActive: true } : {}),
        ...(normalizedSearch ? { name: { contains: normalizedSearch, mode: 'insensitive' } } : {}),
      },
      include: this.productInclude(priceDate),
      orderBy: { sku: 'asc' },
    });
    const catalogOrder = new Map<string, number>(PRODUCT_SKUS.map((sku, index) => [sku, index]));
    return products
      .sort((a, b) => (catalogOrder.get(a.sku) ?? Number.MAX_SAFE_INTEGER) - (catalogOrder.get(b.sku) ?? Number.MAX_SAFE_INTEGER))
      .map((product) => this.toResponse(product));
  }

  async findOne(user: AuthenticatedUser, id: string): Promise<ProductResponse> {
    const shopId = this.requireShop(user);
    await this.ensureCatalog(shopId);
    const product = await this.prisma.product.findFirst({
      where: { id, shopId, sku: { in: PRODUCT_SKUS }, ...(user.role === 'STAFF' ? { isActive: true } : {}) },
      include: this.productInclude(),
    });
    if (!product) throw new NotFoundException('Product not found.');
    return this.toResponse(product);
  }

  async update(user: AuthenticatedUser, id: string, dto: UpdateProductDto): Promise<ProductResponse> {
    const shopId = this.requireShop(user);
    const product = await this.findBossProduct(shopId, id);
    const updated = await this.prisma.product.update({
      where: { id: product.id },
      data: {
        ...(dto.isActive === undefined ? {} : { isActive: dto.isActive }),
        ...(dto.reorderLevelKg === undefined ? {} : { reorderLevelKg: new Prisma.Decimal(dto.reorderLevelKg) }),
      },
      include: this.productInclude(),
    });
    if (this.notifications) {
      void Promise.all(updated.packaging.map((item) => this.notifications!.evaluateLowStock(shopId, item.id)));
    }
    return this.toResponse(updated);
  }

  async updatePackaging(user: AuthenticatedUser, id: string, packagingId: string, dto: UpdateProductPackagingDto): Promise<ProductResponse> {
    const shopId = this.requireShop(user);
    const product = await this.findBossProduct(shopId, id);
    const packaging = await this.prisma.productPackaging.findFirst({ where: { id: packagingId, productId: product.id } });
    if (!packaging) throw new NotFoundException('Packaging configuration not found.');

    await this.prisma.$transaction(async (tx) => {
      await tx.productPackaging.update({
        where: { id: packaging.id },
        data: {
          ...(dto.packageCount === undefined ? {} : { packageCount: dto.packageCount }),
          ...(dto.reorderLevelKg === undefined ? {} : { reorderLevelKg: new Prisma.Decimal(dto.reorderLevelKg) }),
          ...(dto.isActive === undefined ? {} : { isActive: dto.isActive }),
        },
      });
      await this.syncProductTotals(tx, product.id);
    });

    if (this.notifications) void this.notifications.evaluateLowStock(shopId, packaging.id);
    return this.findOne(user, product.id);
  }

  private async ensureCatalog(shopId: string): Promise<void> {
    await this.prisma.$transaction(async (tx) => {
      for (const catalogProduct of PRODUCT_CATALOG) {
        const product = await tx.product.upsert({
          where: { shopId_sku: { shopId, sku: catalogProduct.sku } },
          create: { shopId, sku: catalogProduct.sku, name: catalogProduct.name },
          update: { name: catalogProduct.name },
        });
        for (const weightKg of catalogProduct.packageWeightsKg) {
          await tx.productPackaging.upsert({
            where: { productId_weightKg: { productId: product.id, weightKg } },
            create: { productId: product.id, weightKg },
            update: {},
          });
        }
        await this.syncProductTotals(tx, product.id);
      }
    });
  }

  private productInclude(effectiveDate?: Date) {
    const today = effectiveDate ?? new Date(`${new Date().toISOString().slice(0, 10)}T00:00:00.000Z`);
    return {
      packaging: {
        orderBy: { weightKg: 'asc' as const },
        include: {
          dailyPrices: {
            where: { effectiveDate: { lte: today } },
            orderBy: [{ effectiveDate: 'desc' as const }, { createdAt: 'desc' as const }, { id: 'desc' as const }],
            take: 1,
          },
        },
      },
    };
  }

  private parseDate(value: string): Date {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) throw new ConflictException('Price date is invalid.');
    const date = new Date(`${value}T00:00:00.000Z`);
    if (Number.isNaN(date.getTime()) || date.toISOString().slice(0, 10) !== value) throw new ConflictException('Price date is invalid.');
    return date;
  }

  private async findBossProduct(shopId: string, id: string): Promise<Product> {
    const product = await this.prisma.product.findFirst({ where: { id, shopId, sku: { in: PRODUCT_SKUS } } });
    if (!product) throw new NotFoundException('Product not found.');
    return product;
  }

  private async syncProductTotals(tx: Prisma.TransactionClient, productId: string): Promise<void> {
    const packaging = await tx.productPackaging.findMany({ where: { productId, isActive: true } });
    const totals = packaging.reduce(
      (result, item) => {
        result.packageCount += item.packageCount;
        result.stockKg = result.stockKg.plus(new Prisma.Decimal(item.weightKg).mul(item.packageCount));
        return result;
      },
      { packageCount: 0, stockKg: new Prisma.Decimal(0) },
    );
    await tx.product.update({ where: { id: productId }, data: { packageCount: totals.packageCount, currentStockKg: totals.stockKg } });
  }

  private toResponse(product: ProductWithPackaging): ProductResponse {
    const packaging = product.packaging.map((item) => {
      const weightKg = Number(item.weightKg);
      const currentPrice = item.dailyPrices[0]?.sellingPricePerKg;
      return { id: item.id, weightKg, packageCount: item.packageCount, stockKg: weightKg * item.packageCount, reorderLevelKg: Number(item.reorderLevelKg), isActive: item.isActive, sellingPricePerKg: currentPrice == null ? null : Number(currentPrice) };
    });
    return {
      id: product.id,
      sku: product.sku,
      name: product.name,
      isActive: product.isActive,
      totalStockKg: packaging.filter((item) => item.isActive).reduce((total, item) => total + item.stockKg, 0),
      totalPackageCount: packaging.filter((item) => item.isActive).reduce((total, item) => total + item.packageCount, 0),
      reorderLevelKg: Number(product.reorderLevelKg),
      packaging,
      createdAt: product.createdAt,
      updatedAt: product.updatedAt,
    };
  }

  private requireShop(user: AuthenticatedUser): string {
    if (!user.shopId) throw new ConflictException('Your account is not linked to a shop.');
    return user.shopId;
  }
}
