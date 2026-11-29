import { ConflictException, Injectable } from '@nestjs/common';
import { StockMovementType, UserRole } from '@prisma/client';

import { AuthenticatedUser } from '../auth/auth.types';
import { PrismaService } from '../prisma/prisma.service';
import {
  DashboardLowStockAlert,
  DashboardNotification,
  DashboardResponse,
  DashboardTransaction,
} from './dashboard.types';

@Injectable()
export class DashboardService {
  constructor(private readonly prisma: PrismaService) {}

  async getDashboard(user: AuthenticatedUser): Promise<DashboardResponse> {
    if (!user.shopId) throw new ConflictException('Your account is not linked to a shop.');

    const shopId = user.shopId;
    const today = this.todayRange();
    const [inventory, received, issued, sales, lowStockAlerts, recentTransactions] = await Promise.all([
      this.prisma.product.aggregate({
        where: { shopId, isActive: true },
        _sum: { currentStockKg: true, packageCount: true },
      }),
      this.prisma.stockMovement.aggregate({
        where: { shopId, type: StockMovementType.IN, transactionDate: today },
        _sum: { quantityKg: true },
      }),
      this.prisma.stockMovement.aggregate({
        where: { shopId, type: StockMovementType.OUT, transactionDate: today },
        _sum: { quantityKg: true },
      }),
      this.prisma.sale.aggregate({
        where: { shopId, transactionDate: today },
        _sum: { totalAmount: true },
      }),
      this.findLowStockAlerts(shopId),
      this.findRecentTransactions(shopId, user.role === UserRole.STAFF ? user.id : undefined),
    ]);

    const commonSummary = {
      currentInventoryKg: this.asNumber(inventory._sum.currentStockKg),
      packageCount: inventory._sum.packageCount ?? 0,
    };
    const notifications = this.toNotifications(lowStockAlerts);
    const quickActions = user.role === UserRole.BOSS
      ? ['PRODUCTS', 'STOCK_IN', 'STOCK_OUT', 'INVENTORY', 'DAILY_PRICES', 'REPORTS', 'STAFF']
      : ['PRODUCTS', 'STOCK_IN', 'STOCK_OUT', 'INVENTORY'];

    if (user.role === UserRole.BOSS) {
      return {
        role: user.role,
        quickActions,
        summary: {
          ...commonSummary,
          stockReceivedKg: this.asNumber(received._sum.quantityKg),
          stockIssuedKg: this.asNumber(issued._sum.quantityKg),
          salesRevenue: this.asNumber(sales._sum.totalAmount),
        },
        recentTransactions,
        lowStockAlerts,
        notifications,
      };
    }

    return {
      role: user.role,
      quickActions,
      summary: commonSummary,
      recentActivities: recentTransactions,
      lowStockAlerts,
      notifications,
    };
  }

  private async findLowStockAlerts(shopId: string): Promise<DashboardLowStockAlert[]> {
    const products = await this.prisma.product.findMany({
      where: { shopId, isActive: true },
      select: { id: true, name: true, currentStockKg: true, reorderLevelKg: true },
      orderBy: { name: 'asc' },
    });

    return products
      .map((product) => ({
        productId: product.id,
        productName: product.name,
        currentStockKg: this.asNumber(product.currentStockKg),
        reorderLevelKg: this.asNumber(product.reorderLevelKg),
      }))
      .filter((product) => product.reorderLevelKg > 0 && product.currentStockKg <= product.reorderLevelKg);
  }

  private async findRecentTransactions(shopId: string, createdById?: string): Promise<DashboardTransaction[]> {
    const [movements, sales] = await Promise.all([
      this.prisma.stockMovement.findMany({
        where: { shopId, ...(createdById ? { createdById } : {}) },
        orderBy: { createdAt: 'desc' },
        take: 10,
        include: {
          product: { select: { name: true } },
          packaging: { select: { weightKg: true } },
          createdBy: { select: { fullName: true } },
        },
      }),
      this.prisma.sale.findMany({
        where: { shopId, ...(createdById ? { createdById } : {}) },
        orderBy: { createdAt: 'desc' },
        take: 10,
        include: { createdBy: { select: { fullName: true } } },
      }),
    ]);

    return [
      ...movements.map((movement) => ({
        id: movement.id,
        type: movement.type === StockMovementType.IN ? 'STOCK_IN' as const : 'STOCK_OUT' as const,
        productName: movement.product.name,
        quantityKg: this.asNumber(movement.quantityKg),
        packagingWeightKg: movement.packaging == null ? null : this.asNumber(movement.packaging.weightKg),
        packageCount: movement.packageCount,
        stockOutType: movement.stockOutType,
        transactionDate: movement.transactionDate,
        amount: null,
        actorName: movement.createdBy.fullName,
        createdAt: movement.createdAt,
      })),
      ...sales.map((sale) => ({
        id: sale.id,
        type: 'SALE' as const,
        productName: null,
        quantityKg: null,
        packagingWeightKg: null,
        packageCount: null,
        stockOutType: null,
        transactionDate: sale.transactionDate,
        amount: this.asNumber(sale.totalAmount),
        actorName: sale.createdBy.fullName,
        createdAt: sale.createdAt,
      })),
    ].sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime()).slice(0, 10);
  }

  private toNotifications(alerts: DashboardLowStockAlert[]): DashboardNotification[] {
    return alerts.map((alert) => ({
      id: `low-stock-${alert.productId}`,
      type: 'LOW_STOCK' as const,
      title: 'လက်ကျန်နည်းနေပါသည်',
      message: `${alert.productName} လက်ကျန် ${this.formatNumber(alert.currentStockKg)} kg ဖြစ်ပါသည်။`,
    }));
  }

  private todayRange(): { gte: Date; lt: Date } {
    const now = new Date();
    // Transaction dates are stored as PostgreSQL DATE values for the shop's
    // business calendar. Derive that calendar date in the configured shop
    // timezone, then use UTC boundaries for the Prisma DATE comparison.
    const timeZone = process.env.APP_TIMEZONE ?? 'Asia/Yangon';
    const dateParts = new Intl.DateTimeFormat('en-US', {
      timeZone,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
    }).formatToParts(now);
    const year = Number(dateParts.find((part) => part.type === 'year')?.value);
    const month = Number(dateParts.find((part) => part.type === 'month')?.value) - 1;
    const day = Number(dateParts.find((part) => part.type === 'day')?.value);
    const start = new Date(Date.UTC(year, month, day));
    return { gte: start, lt: new Date(start.getTime() + 24 * 60 * 60 * 1000) };
  }

  private asNumber(value: unknown): number {
    return value == null ? 0 : Number(value);
  }

  private formatNumber(value: number): string {
    return Number.isInteger(value) ? value.toString() : value.toFixed(2);
  }
}
