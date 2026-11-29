import { Body, Controller, Get, Param, Patch, Post, Req, UseGuards, UsePipes, ValidationPipe } from '@nestjs/common';
import { UserRole } from '@prisma/client';
import { Request } from 'express';

import { AuthenticatedUser, PublicUser } from '../auth/auth.types';
import { CreateStaffDto } from '../auth/dto/create-staff.dto';
import { UpdateStaffStatusDto } from '../auth/dto/update-staff-status.dto';
import { UpdateStaffDto } from '../auth/dto/update-staff.dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Roles } from '../auth/roles.decorator';
import { RolesGuard } from '../auth/roles.guard';
import { StaffService } from './staff.service';

type AuthenticatedRequest = Request & { user: AuthenticatedUser };

@Controller('staff')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(UserRole.BOSS)
export class StaffController {
  constructor(private readonly staffService: StaffService) {}

  @Get()
  list(@Req() request: AuthenticatedRequest): Promise<PublicUser[]> {
    return this.staffService.list(request.user);
  }

  @Get(':id')
  findOne(@Req() request: AuthenticatedRequest, @Param('id') id: string): Promise<PublicUser> {
    return this.staffService.findOne(request.user, id);
  }

  @Post()
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }))
  create(@Req() request: AuthenticatedRequest, @Body() dto: CreateStaffDto): Promise<PublicUser> {
    return this.staffService.create(request.user, dto);
  }

  @Patch(':id/status')
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }))
  updateStatus(@Req() request: AuthenticatedRequest, @Param('id') id: string, @Body() dto: UpdateStaffStatusDto): Promise<PublicUser> {
    return this.staffService.updateStatus(request.user, id, dto);
  }

  @Patch(':id')
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }))
  update(@Req() request: AuthenticatedRequest, @Param('id') id: string, @Body() dto: UpdateStaffDto): Promise<PublicUser> {
    return this.staffService.update(request.user, id, dto);
  }

  @Get(':id/activity')
  activity(@Req() request: AuthenticatedRequest, @Param('id') id: string): Promise<import('./staff.types').StaffActivityResponse[]> {
    return this.staffService.activity(request.user, id);
  }
}
