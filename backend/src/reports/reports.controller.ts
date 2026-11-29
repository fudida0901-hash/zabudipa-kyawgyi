import { BadRequestException, Controller, Get, Query, Req, Res, UseGuards } from '@nestjs/common';
import { UserRole } from '@prisma/client';
import { Request, Response } from 'express';

import { AuthenticatedUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Roles } from '../auth/roles.decorator';
import { RolesGuard } from '../auth/roles.guard';
import { ReportsService } from './reports.service';
import { DailyReportResponse, MonthlyReportResponse } from './reports.types';

type AuthenticatedRequest = Request & { user: AuthenticatedUser };

@Controller('reports')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(UserRole.BOSS)
export class ReportsController {
  constructor(private readonly reportsService: ReportsService) {}

  @Get('daily')
  daily(@Req() request: AuthenticatedRequest, @Query('date') date?: string): Promise<DailyReportResponse> {
    return this.reportsService.daily(request.user, date);
  }

  @Get('monthly')
  monthly(@Req() request: AuthenticatedRequest, @Query('month') month?: string): Promise<MonthlyReportResponse> {
    return this.reportsService.monthly(request.user, month);
  }

  @Get('export')
  async export(@Req() request: AuthenticatedRequest, @Res() response: Response, @Query('type') type = 'daily', @Query('format') format = 'pdf', @Query('date') date?: string, @Query('month') month?: string): Promise<void> {
    if (!['daily', 'monthly'].includes(type)) throw new BadRequestException('Report type must be daily or monthly.');
    const file = await this.reportsService.exportReport(request.user, type, format, date, month);
    response.set({ 'Content-Type': file.contentType, 'Content-Disposition': `attachment; filename="${file.fileName}"`, 'Content-Length': file.buffer.length.toString() });
    response.send(file.buffer);
  }
}
