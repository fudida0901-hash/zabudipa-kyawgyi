export interface ReportMovementTotals {
  packageCount: number;
  quantityKg: number;
}

export interface ReportPackagingBreakdown {
  id: string;
  weightKg: number;
  currentPackageCount: number;
  currentStockKg: number;
  stockInPackages: number;
  stockInKg: number;
  stockOutPackages: number;
  stockOutKg: number;
  salesRevenue: number;
}

export interface ReportProductBreakdown {
  productId: string;
  sku: string;
  productName: string;
  currentPackageCount: number;
  currentStockKg: number;
  stockInPackages: number;
  stockInKg: number;
  stockOutPackages: number;
  stockOutKg: number;
  salesRevenue: number;
  packaging: ReportPackagingBreakdown[];
}

export interface ReportTransaction {
  id: string;
  transactionDate: string;
  createdAt: Date;
  type: 'STOCK_IN' | 'STOCK_OUT' | 'SALE';
  stockOutType: string | null;
  productName: string | null;
  packagingWeightKg: number | null;
  packageCount: number | null;
  quantityKg: number | null;
  amount: number | null;
  staffName: string;
}

export interface ReportPriceHistory {
  id: string;
  effectiveDate: string;
  productName: string;
  packagingWeightKg: number;
  purchasePricePerKg: number;
  sellingPricePerKg: number;
  changedBy: string;
  createdAt: Date;
}

export interface ReportDailySummary {
  date: string;
  stockInKg: number;
  stockInPackages: number;
  stockOutKg: number;
  stockOutPackages: number;
  salesRevenue: number;
}

export interface DailyReportResponse {
  period: 'DAILY';
  date: string;
  stockIn: ReportMovementTotals;
  stockOut: ReportMovementTotals;
  salesRevenue: number;
  currentInventoryKg: number;
  currentPackageCount: number;
  products: ReportProductBreakdown[];
  transactions: ReportTransaction[];
  priceHistory: ReportPriceHistory[];
}

export interface MonthlyReportResponse {
  period: 'MONTHLY';
  month: string;
  stockIn: ReportMovementTotals;
  stockOut: ReportMovementTotals;
  salesRevenue: number;
  currentInventoryKg: number;
  currentPackageCount: number;
  products: ReportProductBreakdown[];
  dailySummaries: ReportDailySummary[];
  transactions: ReportTransaction[];
  priceHistory: ReportPriceHistory[];
}

export type ReportResponse = DailyReportResponse | MonthlyReportResponse;
