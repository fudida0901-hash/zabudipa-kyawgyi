CREATE TYPE "StockOutType" AS ENUM ('SALE', 'INTERNAL_USE', 'DAMAGED_LOST', 'OTHER_ADJUSTMENT');

ALTER TABLE "ProductPackaging" ADD COLUMN "sellingPricePerKg" DECIMAL(12,2);

ALTER TABLE "StockMovement"
    ADD COLUMN "stockOutType" "StockOutType",
    ADD COLUMN "packagingId" TEXT,
    ADD COLUMN "transactionDate" DATE NOT NULL DEFAULT CURRENT_DATE,
    ADD COLUMN "unitPricePerKg" DECIMAL(12,2),
    ADD COLUMN "amount" DECIMAL(12,2),
    ADD COLUMN "idempotencyKey" TEXT;

CREATE INDEX "StockMovement_shopId_transactionDate_idx" ON "StockMovement"("shopId", "transactionDate");
CREATE UNIQUE INDEX "StockMovement_createdById_idempotencyKey_key" ON "StockMovement"("createdById", "idempotencyKey");

ALTER TABLE "StockMovement" ADD CONSTRAINT "StockMovement_packagingId_fkey" FOREIGN KEY ("packagingId") REFERENCES "ProductPackaging"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "Sale" ADD COLUMN "transactionDate" DATE NOT NULL DEFAULT CURRENT_DATE;
