import { ConflictException } from '@nestjs/common';
import { Prisma, StockMovementType, StockOutType, UserRole } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { StockMovementsService } from './stock-movements.service';

const user: AuthenticatedUser = {
  id: 'user-1',
  shopId: 'shop-1',
  fullName: 'Boss',
  phone: '09123456789',
  username: 'boss',
  role: UserRole.BOSS,
  isActive: true,
};

const dto = {
  type: StockMovementType.OUT,
  productId: 'product-1',
  packagingId: 'packaging-1',
  packageCount: 2,
  transactionDate: '2026-11-29',
  stockOutType: StockOutType.SALE,
  idempotencyKey: 'mobile-test-idempotency-1',
};

describe('StockMovementsService', () => {
  it('rejects stock-out when the atomic package balance update affects no row', async () => {
    const productUpdate = jest.fn();
    const transaction = {
      stockMovement: { findFirst: jest.fn().mockResolvedValue(null), create: jest.fn() },
      product: { findFirst: jest.fn().mockResolvedValue({ id: 'product-1' }), update: productUpdate },
      productPackaging: { findFirst: jest.fn().mockResolvedValue({ id: 'packaging-1', weightKg: new Prisma.Decimal(5), packageCount: 1, dailyPrices: [{ sellingPricePerKg: new Prisma.Decimal(100) }] }), updateMany: jest.fn().mockResolvedValue({ count: 0 }) },
      sale: { create: jest.fn() },
    };
    const prisma = { $transaction: jest.fn(async (callback: (tx: typeof transaction) => unknown) => callback(transaction)) };
    const service = new StockMovementsService(prisma as never);

    await expect(service.create(user, dto)).rejects.toBeInstanceOf(ConflictException);
    expect(productUpdate).not.toHaveBeenCalled();
    expect(transaction.sale.create).not.toHaveBeenCalled();
  });

  it('stores a sale amount from the server-side packaging price per package', async () => {
    const created = {
      id: 'movement-1',
      type: StockMovementType.OUT,
      stockOutType: StockOutType.SALE,
      transactionDate: new Date('2026-11-29T00:00:00.000Z'),
      quantityKg: new Prisma.Decimal(100),
      packageCount: 2,
      amount: new Prisma.Decimal(100000),
      unitPricePerKg: new Prisma.Decimal(50000),
      note: null,
      createdAt: new Date('2026-11-29T01:00:00.000Z'),
      product: { id: 'product-1', name: '910', sku: '910' },
      packaging: { id: 'packaging-1', weightKg: new Prisma.Decimal(50), sellingPricePerKg: new Prisma.Decimal(50000) },
      createdBy: { id: user.id, fullName: user.fullName },
    };
    const transaction = {
      stockMovement: { findFirst: jest.fn().mockResolvedValue(null), create: jest.fn().mockResolvedValue(created) },
      product: { findFirst: jest.fn().mockResolvedValue({ id: 'product-1' }), update: jest.fn() },
      productPackaging: { findFirst: jest.fn().mockResolvedValue({ id: 'packaging-1', weightKg: new Prisma.Decimal(50), packageCount: 10, dailyPrices: [{ sellingPricePerKg: new Prisma.Decimal(50000) }] }), updateMany: jest.fn().mockResolvedValue({ count: 1 }) },
      sale: { create: jest.fn() },
    };
    const prisma = { $transaction: jest.fn(async (callback: (tx: typeof transaction) => unknown) => callback(transaction)) };
    const service = new StockMovementsService(prisma as never);

    const result = await service.create(user, dto);

    expect(transaction.stockMovement.create).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ quantityKg: new Prisma.Decimal(100), amount: new Prisma.Decimal(100000), unitPricePerKg: new Prisma.Decimal(50000) }) }));
    expect(transaction.sale.create).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ totalAmount: new Prisma.Decimal(100000) }) }));
    expect(result.amount).toBe(100000);
  });
});
