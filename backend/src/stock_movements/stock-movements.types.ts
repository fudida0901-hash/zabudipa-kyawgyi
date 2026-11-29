import { StockMovementType, StockOutType } from '@prisma/client';

export interface StockMovementResponse {
  id: string;
  type: StockMovementType;
  stockOutType: StockOutType | null;
  transactionDate: string;
  product: { id: string; name: string; sku: string };
  packaging: { id: string; weightKg: number };
  packageCount: number;
  quantityKg: number;
  sellingPricePerKg: number | null;
  amount: number | null;
  note: string | null;
  createdBy: { id: string; fullName: string };
  createdAt: Date;
}
