export interface StaffActivityResponse {
  id: string;
  transactionDate: string;
  createdAt: Date;
  type: 'STOCK_IN' | 'STOCK_OUT';
  stockOutType: string | null;
  productName: string;
  packagingWeightKg: number | null;
  packageCount: number;
  quantityKg: number;
  amount: number | null;
  staffName: string;
}
