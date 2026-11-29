import { IsPhoneNumber, IsString, Matches, MinLength } from 'class-validator';

export class RegisterBossDto {
  @IsString()
  @MinLength(2)
  shopName!: string;

  @IsString()
  @MinLength(2)
  fullName!: string;

  @IsPhoneNumber()
  phone!: string;

  @IsString()
  @MinLength(3)
  @Matches(/^[a-zA-Z0-9._-]+$/, { message: 'username contains unsupported characters' })
  username!: string;

  @IsString()
  @MinLength(8)
  password!: string;

  @IsString()
  @MinLength(8)
  confirmPassword!: string;

  @IsString()
  @MinLength(8)
  registrationCode!: string;
}
