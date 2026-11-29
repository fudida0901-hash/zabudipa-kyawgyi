import { Type } from 'class-transformer';
import { IsDateString, IsEnum, IsInt, IsOptional, IsString, IsUUID, MaxLength, Min, MinLength } from 'class-validator';
import { StockMovementType, StockOutType } from '@prisma/client';

export class CreateStockMovementDto {
  @IsEnum(StockMovementType)
  type!: StockMovementType;

  @IsUUID()
  productId!: string;

  @IsUUID()
  packagingId!: string;

  @Type(() => Number)
  @IsInt()
  @Min(1)
  packageCount!: number;

  @IsDateString()
  transactionDate!: string;

  @IsOptional()
  @IsEnum(StockOutType)
  stockOutType?: StockOutType;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;

  @IsString()
  @MinLength(16)
  @MaxLength(128)
  idempotencyKey!: string;
}
