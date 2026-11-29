import { UserRole } from '@prisma/client';

export interface DashboardSummary {
  currentInventoryKg: number;
  packageCount: number;
  stockReceivedKg?: number;
  stockIssuedKg?: number;
  salesRevenue?: number;
}

export interface DashboardTransaction {
  id: string;
  type: 'STOCK_IN' | 'STOCK_OUT' | 'SALE';
  productName: string | null;
  quantityKg: number | null;
  packagingWeightKg?: number | null;
  packageCount?: number | null;
  stockOutType?: string | null;
  transactionDate?: Date | null;
  amount: number | null;
  actorName: string;
  createdAt: Date;
}

export interface DashboardLowStockAlert {
  productId: string;
  productName: string;
  currentStockKg: number;
  reorderLevelKg: number;
}

export interface DashboardNotification {
  id: string;
  type: 'LOW_STOCK';
  title: string;
  message: string;
}

export interface DashboardResponse {
  role: UserRole;
  quickActions: string[];
  summary: DashboardSummary;
  recentTransactions?: DashboardTransaction[];
  recentActivities?: DashboardTransaction[];
  lowStockAlerts: DashboardLowStockAlert[];
  notifications: DashboardNotification[];
}
