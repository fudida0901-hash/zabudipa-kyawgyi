export interface PriceChangedBy {
  id: string;
  fullName: string;
}

export interface PriceSnapshotResponse {
  id: string;
  effectiveDate: string;
  purchasePricePerKg: number | null;
  sellingPricePerKg: number;
  changedBy: PriceChangedBy;
  createdAt: Date;
}

export interface PriceConfigurationResponse {
  product: { id: string; name: string; sku: string };
  packaging: { id: string; weightKg: number };
  current: PriceSnapshotResponse | null;
  previous: PriceSnapshotResponse | null;
  sellingPriceMovement: number | null;
}

export interface PriceHistoryResponse extends PriceSnapshotResponse {
  product: { id: string; name: string; sku: string };
  packaging: { id: string; weightKg: number };
}

export interface PriceChangedEvent {
  shopId: string;
  priceId: string;
  effectiveDate: string;
}
