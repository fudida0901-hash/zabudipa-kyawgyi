import { BadRequestException, Body, Controller, Delete, Get, Param, Patch, Post, Query, Req, UseGuards, UsePipes, ValidationPipe } from '@nestjs/common';
import { NotificationType } from '@prisma/client';
import { Request } from 'express';

import { AuthenticatedUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { RegisterDeviceDto } from './dto/register-device.dto';
import { UpdatePreferenceDto } from './dto/update-preference.dto';
import { NotificationsService } from './notifications.service';
import { NotificationFilter, NotificationResponse, NotificationPreferenceResponse } from './notifications.types';

type AuthenticatedRequest = Request & { user: AuthenticatedUser };

@Controller('notifications')
@UseGuards(JwtAuthGuard)
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

  @Get()
  list(@Req() request: AuthenticatedRequest, @Query('filter') filter?: string): Promise<NotificationResponse[]> {
    if (filter && !['all', 'unread', 'important'].includes(filter)) throw new BadRequestException('Notification filter is invalid.');
    return this.notifications.list(request.user, (filter as NotificationFilter | undefined) ?? 'all');
  }

  @Post(':id/read')
  markRead(@Req() request: AuthenticatedRequest, @Param('id') id: string): Promise<NotificationResponse> {
    return this.notifications.markRead(request.user, id);
  }

  @Post('read-all')
  markAllRead(@Req() request: AuthenticatedRequest): Promise<{ updated: number }> {
    return this.notifications.markAllRead(request.user);
  }

  @Post('devices')
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }))
  registerDevice(@Req() request: AuthenticatedRequest, @Body() dto: RegisterDeviceDto): Promise<void> {
    return this.notifications.registerDevice(request.user, dto);
  }

  @Delete('devices/:token')
  unregisterDevice(@Req() request: AuthenticatedRequest, @Param('token') token: string): Promise<void> {
    return this.notifications.unregisterDevice(request.user, token);
  }

  @Get('preferences')
  preferences(@Req() request: AuthenticatedRequest): Promise<NotificationPreferenceResponse[]> {
    return this.notifications.preferences(request.user);
  }

  @Patch('preferences/:type')
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }))
  updatePreference(@Req() request: AuthenticatedRequest, @Param('type') type: string, @Body() dto: UpdatePreferenceDto): Promise<NotificationPreferenceResponse> {
    if (!Object.values(NotificationType).includes(type as NotificationType)) throw new BadRequestException('Notification type is invalid.');
    return this.notifications.updatePreference(request.user, type as NotificationType, dto);
  }
}
