import { RealtimeGateway } from './realtime.gateway';
import { RealtimeService } from './realtime.service';

describe('RealtimeGateway', () => {
  it('authenticates a socket and joins only its shop room', async () => {
    const jwt = { verifyAsync: jest.fn().mockResolvedValue({ sub: 'user-1' }) };
    const config = { getOrThrow: jest.fn().mockReturnValue('test-secret') };
    const users = {
      findActiveById: jest.fn().mockResolvedValue({ id: 'user-1', shopId: 'shop-1' }),
    };
    const realtime = new RealtimeService();
    const gateway = new RealtimeGateway(jwt as never, config as never, users as never, realtime);
    const client = {
      handshake: { auth: { token: 'jwt-token' }, headers: {} },
      data: {},
      join: jest.fn(),
      disconnect: jest.fn(),
    } as never;

    await gateway.handleConnection(client);

    expect(jwt.verifyAsync).toHaveBeenCalledWith('jwt-token', { secret: 'test-secret' });
    expect(users.findActiveById).toHaveBeenCalledWith('user-1');
    expect((client as never as { join: jest.Mock }).join).toHaveBeenCalledWith('shop:shop-1');
    expect((client as never as { disconnect: jest.Mock }).disconnect).not.toHaveBeenCalled();
  });

  it('disconnects sockets with invalid credentials', async () => {
    const jwt = { verifyAsync: jest.fn().mockRejectedValue(new Error('invalid')) };
    const config = { getOrThrow: jest.fn().mockReturnValue('test-secret') };
    const users = { findActiveById: jest.fn() };
    const gateway = new RealtimeGateway(jwt as never, config as never, users as never, new RealtimeService());
    const client = {
      handshake: { auth: { token: 'bad-token' }, headers: {} },
      data: {},
      join: jest.fn(),
      disconnect: jest.fn(),
    } as never;

    await gateway.handleConnection(client);

    expect((client as never as { disconnect: jest.Mock }).disconnect).toHaveBeenCalledWith(true);
  });
});
