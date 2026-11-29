import { IsIn, IsString, MinLength } from 'class-validator';

export class RegisterDeviceDto {
  @IsString()
  @MinLength(20)
  token!: string;

  @IsString()
  @IsIn(['android', 'ios'])
  platform!: string;
}
