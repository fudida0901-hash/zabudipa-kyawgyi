import { BadRequestException, Body, Controller, Get, MessageEvent, Post, Query, Req, Sse, UseGuards, UsePipes, ValidationPipe } from '@nestjs/common';
import { UserRole } from '@prisma/client';
import { Request } from 'express';
import { map, Observable } from 'rxjs';

import { AuthenticatedUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Roles } from '../auth/roles.decorator';
import { RolesGuard } from '../auth/roles.guard';
import { CreateDailyPriceDto } from './dto/create-daily-price.dto';
import { PriceEventsService } from './price-events.service';
import { PricesService } from './prices.service';
import { PriceChangedEvent, PriceConfigurationResponse, PriceHistoryResponse } from './prices.types';

type AuthenticatedRequest = Request & { user: AuthenticatedUser };

@Controller('prices')
@UseGuards(JwtAuthGuard)
export class PricesController {
  constructor(private readonly pricesService: PricesService, private readonly events: PriceEventsService) {}

  @Get('history')
  @UseGuards(RolesGuard)
  @Roles(UserRole.BOSS)
  history(@Req() request: AuthenticatedRequest, @Query('productId') productId?: string, @Query('packagingId') packagingId?: string): Promise<PriceHistoryResponse[]> {
    return this.pricesService.history(request.user, productId, packagingId);
  }

  @Sse('stream')
  stream(@Req() request: AuthenticatedRequest): Observable<MessageEvent> {
    if (!request.user.shopId) throw new BadRequestException('Your account is not linked to a shop.');
    return this.events.stream(request.user.shopId).pipe(map((event: PriceChangedEvent) => ({ data: event })));
  }

  @Get()
  list(@Req() request: AuthenticatedRequest, @Query('date') date?: string): Promise<PriceConfigurationResponse[]> {
    return this.pricesService.list(request.user, date);
  }

  @Post()
  @UseGuards(RolesGuard)
  @Roles(UserRole.BOSS)
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }))
  create(@Req() request: AuthenticatedRequest, @Body() dto: CreateDailyPriceDto): Promise<PriceConfigurationResponse> {
    return this.pricesService.create(request.user, dto);
  }
}
