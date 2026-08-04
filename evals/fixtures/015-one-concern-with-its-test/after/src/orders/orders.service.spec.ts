import { Test } from '@nestjs/testing';
import { OrdersService } from './orders.service';
import { OrderRepository } from './order.repository';
import { Order } from './order.entity';

describe('OrdersService.cancelForUser', () => {
  let service: OrdersService;
  let repo: { find: jest.Mock; findOne: jest.Mock; save: jest.Mock };

  const pending = {
    id: 'order-1',
    userId: 'user-1',
    status: 'pending',
    total: 42,
    placedAt: new Date('2026-01-05T00:00:00Z'),
  };

  beforeEach(async () => {
    repo = { find: jest.fn(), findOne: jest.fn(), save: jest.fn() };
    const module = await Test.createTestingModule({
      providers: [OrdersService, { provide: OrderRepository, useValue: repo }],
    }).compile();
    service = module.get(OrdersService);
  });

  it('returns the order as cancelled when it is pending and belongs to the caller', async () => {
    repo.findOne.mockResolvedValue({ ...pending });
    repo.save.mockImplementation(async (order: Order) => order);

    const result = await service.cancelForUser('order-1', 'user-1');

    expect(result).toEqual({ ...pending, status: 'cancelled' });
  });

  it('returns null when the order is no longer pending', async () => {
    repo.findOne.mockResolvedValue({ ...pending, status: 'shipped' });

    expect(await service.cancelForUser('order-1', 'user-1')).toBeNull();
  });

  it('returns null when no order matches both the id and the caller', async () => {
    repo.findOne.mockResolvedValue(null);

    expect(await service.cancelForUser('order-9', 'user-1')).toBeNull();
  });
});
