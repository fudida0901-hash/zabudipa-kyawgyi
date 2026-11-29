import { BadRequestException, Body, Controller, Get, Post, Query, Req, UseGuards, UsePipes, ValidationPipe } from '@nestjs/common';
import { StockMovementType } from '@prisma/client';
import { Request } from 'express';

import { AuthenticatedUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CreateStockMovementDto } from './dto/create-stock-movement.dto';
import { StockMovementsService } from './stock-movements.service';
import { StockMovementResponse } from './stock-movements.types';

type AuthenticatedRequest = Request & { user: AuthenticatedUser };

@Controller('stock-movements')
@UseGuards(JwtAuthGuard)
export class StockMovementsController {
  constructor(private readonly stockMovementsService: StockMovementsService) {}

  @Get()
  list(@Req() request: AuthenticatedRequest, @Query('type') type?: StockMovementType): Promise<StockMovementResponse[]> {
    if (type && !Object.values(StockMovementType).includes(type)) throw new BadRequestException('Movement type must be IN or OUT.');
    return this.stockMovementsService.list(request.user, type);
  }

  @Post()
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }))
  create(@Req() request: AuthenticatedRequest, @Body() dto: CreateStockMovementDto): Promise<StockMovementResponse> {
    return this.stockMovementsService.create(request.user, dto);
  }
}
