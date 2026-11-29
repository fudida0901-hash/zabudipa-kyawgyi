import { Body, Controller, Get, Param, Patch, Query, Req, UseGuards, UsePipes, ValidationPipe } from '@nestjs/common';
import { UserRole } from '@prisma/client';
import { Request } from 'express';

import { AuthenticatedUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Roles } from '../auth/roles.decorator';
import { RolesGuard } from '../auth/roles.guard';
import { UpdateProductPackagingDto } from './dto/update-product-packaging.dto';
import { UpdateProductDto } from './dto/update-product.dto';
import { ProductsService } from './products.service';
import { ProductResponse } from './product.types';

type AuthenticatedRequest = Request & { user: AuthenticatedUser };

@Controller('products')
@UseGuards(JwtAuthGuard)
export class ProductsController {
  constructor(private readonly productsService: ProductsService) {}

  @Get()
  list(@Req() request: AuthenticatedRequest, @Query('search') search?: string, @Query('date') date?: string): Promise<ProductResponse[]> {
    return this.productsService.list(request.user, search, date);
  }

  @Get(':id')
  findOne(@Req() request: AuthenticatedRequest, @Param('id') id: string): Promise<ProductResponse> {
    return this.productsService.findOne(request.user, id);
  }

  @Patch(':id')
  @UseGuards(RolesGuard)
  @Roles(UserRole.BOSS)
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }))
  update(@Req() request: AuthenticatedRequest, @Param('id') id: string, @Body() dto: UpdateProductDto): Promise<ProductResponse> {
    return this.productsService.update(request.user, id, dto);
  }

  @Patch(':id/packaging/:packagingId')
  @UseGuards(RolesGuard)
  @Roles(UserRole.BOSS)
  @UsePipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }))
  updatePackaging(@Req() request: AuthenticatedRequest, @Param('id') id: string, @Param('packagingId') packagingId: string, @Body() dto: UpdateProductPackagingDto): Promise<ProductResponse> {
    return this.productsService.updatePackaging(request.user, id, packagingId, dto);
  }
}
