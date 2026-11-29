CREATE TABLE "DailyPrice" (
    "id" TEXT NOT NULL,
    "shopId" TEXT NOT NULL,
    "productId" TEXT NOT NULL,
    "packagingId" TEXT NOT NULL,
    "effectiveDate" DATE NOT NULL,
    "purchasePricePerKg" DECIMAL(12,2) NOT NULL,
    "sellingPricePerKg" DECIMAL(12,2) NOT NULL,
    "changedById" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "DailyPrice_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "DailyPrice_shopId_effectiveDate_idx" ON "DailyPrice"("shopId", "effectiveDate");
CREATE INDEX "DailyPrice_packagingId_effectiveDate_idx" ON "DailyPrice"("packagingId", "effectiveDate");
CREATE INDEX "DailyPrice_changedById_createdAt_idx" ON "DailyPrice"("changedById", "createdAt");

ALTER TABLE "DailyPrice" ADD CONSTRAINT "DailyPrice_shopId_fkey" FOREIGN KEY ("shopId") REFERENCES "Shop"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DailyPrice" ADD CONSTRAINT "DailyPrice_productId_fkey" FOREIGN KEY ("productId") REFERENCES "Product"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DailyPrice" ADD CONSTRAINT "DailyPrice_packagingId_fkey" FOREIGN KEY ("packagingId") REFERENCES "ProductPackaging"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DailyPrice" ADD CONSTRAINT "DailyPrice_changedById_fkey" FOREIGN KEY ("changedById") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
