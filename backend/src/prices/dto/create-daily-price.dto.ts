import { Type } from 'class-transformer';
import { IsDateString, IsNumber, IsUUID, Min } from 'class-validator';

export class CreateDailyPriceDto {
  @IsUUID()
  productId!: string;

  @IsUUID()
  packagingId!: string;

  @IsDateString()
  effectiveDate!: string;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  purchasePricePerKg!: number;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  sellingPricePerKg!: number;
}
