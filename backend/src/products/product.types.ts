export interface ProductPackagingResponse {
  id: string;
  weightKg: number;
  packageCount: number;
  stockKg: number;
  reorderLevelKg: number;
  isActive: boolean;
  sellingPricePerKg: number | null;
}

export interface ProductResponse {
  id: string;
  sku: string;
  name: string;
  isActive: boolean;
  totalStockKg: number;
  totalPackageCount: number;
  reorderLevelKg: number;
  packaging: ProductPackagingResponse[];
  createdAt: Date;
  updatedAt: Date;
}
