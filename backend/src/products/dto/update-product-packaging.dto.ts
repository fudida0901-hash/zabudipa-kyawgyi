import { Type } from 'class-transformer';
import { IsBoolean, IsInt, IsNumber, IsOptional, Min } from 'class-validator';

export class UpdateProductPackagingDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  packageCount?: number;

  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0)
  reorderLevelKg?: number;

  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

}
