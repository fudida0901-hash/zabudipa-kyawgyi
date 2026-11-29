ALTER TYPE "UserRole" ADD VALUE 'SYSTEM_ADMIN';

ALTER TABLE "RegistrationCode"
ADD COLUMN "issuedById" TEXT;

CREATE INDEX "RegistrationCode_issuedById_idx" ON "RegistrationCode"("issuedById");

ALTER TABLE "RegistrationCode"
ADD CONSTRAINT "RegistrationCode_issuedById_fkey"
FOREIGN KEY ("issuedById") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
