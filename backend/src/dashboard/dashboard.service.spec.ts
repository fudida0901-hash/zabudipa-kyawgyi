import { StockMovementType, UserRole } from '@prisma/client';

import { PrismaService } from '../prisma/prisma.service';
import { DashboardService } from './dashboard.service';

describe('DashboardService', () => {
  const productAggregate = jest.fn();
  const productFindMany = jest.fn();
  const movementAggregate = jest.fn();
  const movementFindMany = jest.fn();
  const saleAggregate = jest.fn();
  const saleFindMany = jest.fn();
  const prisma = {
    product: { aggregate: productAggregate, findMany: productFindMany },
    stockMovement: { aggregate: movementAggregate, findMany: movementFindMany },
    sale: { aggregate: saleAggregate, findMany: saleFindMany },
  } as unknown as PrismaService;
  const service = new DashboardService(prisma);

  beforeEach(() => {
    jest.clearAllMocks();
    productAggregate.mockResolvedValue({ _sum: { currentStockKg: 12.5, packageCount: 3 } });
    productFindMany.mockResolvedValue([]);
    movementAggregate.mockResolvedValue({ _sum: { quantityKg: 4 } });
    movementFindMany.mockResolvedValue([]);
    saleAggregate.mockResolvedValue({ _sum: { totalAmount: 100 } });
    saleFindMany.mockResolvedValue([]);
  });

  it('returns Boss metrics and Boss-only quick actions', async () => {
    const result = await service.getDashboard({
      id: 'boss-id',
      shopId: 'shop-id',
      fullName: 'Boss',
      phone: '+959000000000',
      username: 'boss',
      role: UserRole.BOSS,
      isActive: true,
    });

    expect(result.role).toBe(UserRole.BOSS);
    expect(result.quickActions).toEqual(['PRODUCTS', 'STOCK_IN', 'STOCK_OUT', 'INVENTORY', 'DAILY_PRICES', 'REPORTS', 'STAFF']);
    expect(result.summary).toEqual({ currentInventoryKg: 12.5, packageCount: 3, stockReceivedKg: 4, stockIssuedKg: 4, salesRevenue: 100 });
    expect(result.recentTransactions).toEqual([]);
    expect(result.recentActivities).toBeUndefined();
  });

  it('returns Staff operational metrics without Boss-only figures or actions', async () => {
    const result = await service.getDashboard({
      id: 'staff-id',
      shopId: 'shop-id',
      fullName: 'Staff',
      phone: '+959000000001',
      username: 'staff',
      role: UserRole.STAFF,
      isActive: true,
    });

    expect(result.role).toBe(UserRole.STAFF);
    expect(result.quickActions).toEqual(['PRODUCTS', 'STOCK_IN', 'STOCK_OUT', 'INVENTORY']);
    expect(result.summary).toEqual({ currentInventoryKg: 12.5, packageCount: 3 });
    expect(result.recentActivities).toEqual([]);
    expect(result.recentTransactions).toBeUndefined();
  });

  it('returns complete package details for recent stock-out transactions', async () => {
    const createdAt = new Date('2026-11-29T01:00:00.000Z');
    movementFindMany.mockResolvedValue([
      {
        id: 'movement-1',
        type: StockMovementType.OUT,
        stockOutType: 'DAMAGED_LOST',
        quantityKg: 20,
        packageCount: 4,
        transactionDate: new Date('2026-11-29T00:00:00.000Z'),
        createdAt,
        product: { name: '950' },
        packaging: { weightKg: 5 },
        createdBy: { fullName: 'Staff' },
      },
    ]);

    const result = await service.getDashboard({
      id: 'boss-id',
      shopId: 'shop-id',
      fullName: 'Boss',
      phone: '+959000000000',
      username: 'boss',
      role: UserRole.BOSS,
      isActive: true,
    });

    expect(result.recentTransactions?.[0]).toMatchObject({
      id: 'movement-1',
      type: 'STOCK_OUT',
      productName: '950',
      packagingWeightKg: 5,
      packageCount: 4,
      quantityKg: 20,
      stockOutType: 'DAMAGED_LOST',
    });
  });

  it('uses the local shop calendar date for today metrics', () => {
    jest.useFakeTimers().setSystemTime(new Date('2026-11-28T23:01:00.000Z'));
    const previousTimeZone = process.env.APP_TIMEZONE;
    process.env.APP_TIMEZONE = 'Asia/Yangon';

    try {
      const range = (service as unknown as { todayRange: () => { gte: Date; lt: Date } }).todayRange();

      expect(range).toEqual({
        gte: new Date('2026-11-29T00:00:00.000Z'),
        lt: new Date('2026-11-30T00:00:00.000Z'),
      });
    } finally {
      if (previousTimeZone === undefined) {
        delete process.env.APP_TIMEZONE;
      } else {
        process.env.APP_TIMEZONE = previousTimeZone;
      }
      jest.useRealTimers();
    }
  });
});
