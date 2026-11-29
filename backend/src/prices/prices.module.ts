import { Module } from '@nestjs/common';

import { AuthModule } from '../auth/auth.module';
import { ProductsModule } from '../products/products.module';
import { RealtimeModule } from '../realtime/realtime.module';
import { PriceEventsService } from './price-events.service';
import { NotificationsModule } from '../notifications/notifications.module';
import { PricesController } from './prices.controller';
import { PricesService } from './prices.service';

@Module({
  imports: [AuthModule, ProductsModule, RealtimeModule, NotificationsModule],
  controllers: [PricesController],
  providers: [PriceEventsService, PricesService],
})
export class PricesModule {}
