import { Body, Controller, Get, Post, Req, UseGuards } from '@nestjs/common';
import { UserRole } from '@prisma/client';
import { Request } from 'express';

import { JwtAuthGuard } from './jwt-auth.guard';
import { AuthenticatedUser, AuthResponse, PublicUser, RegistrationCodeResponse } from './auth.types';
import { AuthService } from './auth.service';
import { GenerateRegistrationCodeDto } from './dto/generate-registration-code.dto';
import { LoginDto } from './dto/login.dto';
import { RegisterBossDto } from './dto/register-boss.dto';
import { Roles } from './roles.decorator';
import { RolesGuard } from './roles.guard';

type AuthenticatedRequest = Request & { user: AuthenticatedUser };

@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Post('register/boss')
  registerBoss(@Body() dto: RegisterBossDto): Promise<AuthResponse> {
    return this.authService.registerBoss(dto);
  }

  @Post('registration-codes')
  @UseGuards(JwtAuthGuard, RolesGuard)
  @Roles(UserRole.SYSTEM_ADMIN)
  generateRegistrationCode(@Req() request: AuthenticatedRequest, @Body() dto: GenerateRegistrationCodeDto): Promise<RegistrationCodeResponse> {
    return this.authService.generateRegistrationCode(request.user, dto);
  }

  @Post('login')
  login(@Body() dto: LoginDto): Promise<AuthResponse> {
    return this.authService.login(dto);
  }

  @Get('me')
  @UseGuards(JwtAuthGuard)
  me(@Req() request: AuthenticatedRequest): Promise<PublicUser> {
    return this.authService.getMe(request.user);
  }
}
