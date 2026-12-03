ALTER TABLE "Comparison"
ADD COLUMN "clientId" TEXT,
ADD COLUMN "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
ADD COLUMN "deletedAt" TIMESTAMP(3);

UPDATE "Comparison"
SET "clientId" = 'legacy-' || "id"
WHERE "clientId" IS NULL;

ALTER TABLE "Comparison"
ALTER COLUMN "clientId" SET NOT NULL;

CREATE UNIQUE INDEX "Comparison_userId_clientId_key"
ON "Comparison"("userId", "clientId");

DROP INDEX "Comparison_userId_createdAt_idx";

CREATE INDEX "Comparison_userId_createdAt_id_idx"
ON "Comparison"("userId", "createdAt", "id");
