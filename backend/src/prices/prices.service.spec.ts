import { Prisma, UserRole } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { PricesService } from './prices.service';

const user: AuthenticatedUser = {
  id: 'boss-1',
  shopId: 'shop-1',
  fullName: 'Boss',
  phone: '09123456789',
  username: 'boss',
  role: UserRole.BOSS,
  isActive: true,
};

describe('PricesService', () => {
  it('returns the current and previous snapshots with the selling price movement', async () => {
    const prisma = {
      productPackaging: {
        findMany: jest.fn().mockResolvedValue([
          {
            id: 'packaging-1',
            weightKg: new Prisma.Decimal(5),
            product: { id: 'product-1', name: '950', sku: '950' },
            dailyPrices: [
              {
                id: 'price-2',
                effectiveDate: new Date('2026-11-29T00:00:00.000Z'),
                purchasePricePerKg: new Prisma.Decimal(80),
                sellingPricePerKg: new Prisma.Decimal(120),
                changedBy: { id: 'boss-1', fullName: 'Boss' },
                createdAt: new Date('2026-11-29T01:00:00.000Z'),
              },
              {
                id: 'price-1',
                effectiveDate: new Date('2026-11-28T00:00:00.000Z'),
                purchasePricePerKg: new Prisma.Decimal(70),
                sellingPricePerKg: new Prisma.Decimal(100),
                changedBy: { id: 'boss-1', fullName: 'Boss' },
                createdAt: new Date('2026-11-28T01:00:00.000Z'),
              },
            ],
          },
        ]),
      },
    };
    const productsService = { list: jest.fn().mockResolvedValue([]) };
    const events = { publish: jest.fn() };
    const service = new PricesService(prisma as never, productsService as never, events as never);

    const result = await service.list(user, '2026-11-29');

    expect(result[0].current?.sellingPricePerKg).toBe(120);
    expect(result[0].previous?.sellingPricePerKg).toBe(100);
    expect(result[0].sellingPriceMovement).toBe(20);
  });
});
