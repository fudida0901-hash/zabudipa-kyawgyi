import { Prisma, StockMovementType, UserRole } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { ReportsService } from './reports.service';

const boss: AuthenticatedUser = {
  id: 'boss-1',
  shopId: 'shop-1',
  fullName: 'Boss',
  phone: '09123456789',
  username: 'boss',
  role: UserRole.BOSS,
  isActive: true,
};

describe('ReportsService', () => {
  it('calculates daily stock, revenue, current inventory, and product totals from records', async () => {
    const prisma = {
      product: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'product-1',
            sku: '950',
            name: '950',
            packageCount: 10,
            currentStockKg: new Prisma.Decimal(50),
            packaging: [{ id: 'packaging-1', weightKg: new Prisma.Decimal(5), packageCount: 10 }],
          },
        ]),
      },
      stockMovement: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'movement-in',
            productId: 'product-1',
            packagingId: 'packaging-1',
            type: StockMovementType.IN,
            stockOutType: null,
            quantityKg: new Prisma.Decimal(20),
            packageCount: 4,
            transactionDate: new Date('2026-11-29T00:00:00.000Z'),
            amount: null,
            createdAt: new Date('2026-11-29T01:00:00.000Z'),
            product: { name: '950' },
            packaging: { weightKg: new Prisma.Decimal(5) },
            createdBy: { fullName: 'Staff' },
          },
          {
            id: 'movement-out',
            productId: 'product-1',
            packagingId: 'packaging-1',
            type: StockMovementType.OUT,
            stockOutType: 'SALE',
            quantityKg: new Prisma.Decimal(5),
            packageCount: 1,
            transactionDate: new Date('2026-11-29T00:00:00.000Z'),
            amount: new Prisma.Decimal(600),
            createdAt: new Date('2026-11-29T02:00:00.000Z'),
            product: { name: '950' },
            packaging: { weightKg: new Prisma.Decimal(5) },
            createdBy: { fullName: 'Staff' },
          },
        ]),
      },
      sale: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'sale-1',
            totalAmount: new Prisma.Decimal(600),
            transactionDate: new Date('2026-11-29T00:00:00.000Z'),
            createdAt: new Date('2026-11-29T02:00:00.000Z'),
            createdBy: { fullName: 'Staff' },
            items: [{ productId: 'product-1', quantityKg: new Prisma.Decimal(5), amount: new Prisma.Decimal(600), product: { name: '950' } }],
          },
        ]),
      },
      dailyPrice: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const service = new ReportsService(prisma as never);

    const report = await service.daily(boss, '2026-11-29');

    expect(report.stockIn).toEqual({ packageCount: 4, quantityKg: 20 });
    expect(report.stockOut).toEqual({ packageCount: 1, quantityKg: 5 });
    expect(report.salesRevenue).toBe(600);
    expect(report.currentInventoryKg).toBe(50);
    expect(report.currentPackageCount).toBe(10);
    expect(report.products[0]).toMatchObject({ stockInKg: 20, stockOutKg: 5, salesRevenue: 600 });
    expect(report.products[0].packaging[0]).toMatchObject({ salesRevenue: 600 });

    const monthly = await service.monthly(boss, '2026-11');
    const activeDay = monthly.dailySummaries.find((item) => item.date === '2026-11-29');
    expect(monthly.salesRevenue).toBe(600);
    expect(activeDay).toMatchObject({ stockInKg: 20, stockOutKg: 5, salesRevenue: 600 });
  });
});
