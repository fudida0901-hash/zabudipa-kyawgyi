import { IsPhoneNumber, IsString, MinLength } from 'class-validator';

export class UpdateStaffDto {
  @IsString()
  @MinLength(2)
  fullName!: string;

  @IsPhoneNumber()
  phone!: string;
}
