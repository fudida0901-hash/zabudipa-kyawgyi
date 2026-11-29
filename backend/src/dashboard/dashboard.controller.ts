import { Controller, Get, Req, UseGuards } from '@nestjs/common';
import { Request } from 'express';

import { AuthenticatedUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { DashboardResponse } from './dashboard.types';
import { DashboardService } from './dashboard.service';

type AuthenticatedRequest = Request & { user: AuthenticatedUser };

@Controller('dashboard')
@UseGuards(JwtAuthGuard)
export class DashboardController {
  constructor(private readonly dashboardService: DashboardService) {}

  @Get()
  get(@Req() request: AuthenticatedRequest): Promise<DashboardResponse> {
    return this.dashboardService.getDashboard(request.user);
  }
}
