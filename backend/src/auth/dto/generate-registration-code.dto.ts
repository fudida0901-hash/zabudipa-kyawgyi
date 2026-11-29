import { IsInt, IsOptional, Max, Min } from 'class-validator';

export class GenerateRegistrationCodeDto {
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(1440)
  expiresInMinutes?: number;
}
