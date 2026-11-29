import { RealtimeService } from './realtime.service';

describe('RealtimeService', () => {
  it('publishes events to the authenticated shop room', () => {
    const emit = jest.fn();
    const server = { to: jest.fn().mockReturnValue({ emit }) } as never;
    const service = new RealtimeService();

    service.attachServer(server);
    service.publishShop('shop-1', 'stock.changed', { movementId: 'movement-1' });

    expect((server as never as { to: jest.Mock }).to).toHaveBeenCalledWith('shop:shop-1');
    expect(emit).toHaveBeenCalledWith('stock.changed', { movementId: 'movement-1' });
  });
});
