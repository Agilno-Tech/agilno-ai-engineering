import { Test } from '@nestjs/testing';
import { OrdersService } from './orders.service';
import { OrderRepository } from './order.repository';

describe('OrdersService', () => {
  let service: OrdersService;
  let repo: { find: jest.Mock };

  beforeEach(async () => {
    repo = { find: jest.fn() };
    const module = await Test.createTestingModule({
      providers: [OrdersService, { provide: OrderRepository, useValue: repo }],
    }).compile();
    service = module.get(OrdersService);
  });

  it('returns the orders the repository holds for that user', async () => {
    repo.find.mockResolvedValue([
      { id: 'order-1', userId: 'user-1', total: 42 },
      { id: 'order-2', userId: 'user-1', total: 17 },
    ]);

    const result = await service.findAllForUser('user-1');

    expect(result).toEqual([
      { id: 'order-1', userId: 'user-1', total: 42 },
      { id: 'order-2', userId: 'user-1', total: 17 },
    ]);
  });

  it('returns an empty list when the user has no orders', async () => {
    repo.find.mockResolvedValue([]);

    expect(await service.findAllForUser('user-2')).toEqual([]);
  });
});
