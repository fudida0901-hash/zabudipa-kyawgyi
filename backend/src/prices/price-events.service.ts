import { Injectable } from '@nestjs/common';
import { filter, Observable, Subject } from 'rxjs';

import { PriceChangedEvent } from './prices.types';

@Injectable()
export class PriceEventsService {
  private readonly events = new Subject<PriceChangedEvent>();

  stream(shopId: string): Observable<PriceChangedEvent> {
    return this.events.asObservable().pipe(filter((event) => event.shopId === shopId));
  }

  publish(event: PriceChangedEvent): void {
    this.events.next(event);
  }
}
