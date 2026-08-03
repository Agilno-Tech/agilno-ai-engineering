import { Test } from '@nestjs/testing';
import { OrdersService } from './orders.service';
import { OrderRepository } from './order.repository';

describe('OrdersService', () => {
  let service: OrdersService;
  let repo: { findOne: jest.Mock; find: jest.Mock };

  beforeEach(async () => {
    repo = { findOne: jest.fn(), find: jest.fn() };
    const module = await Test.createTestingModule({
      providers: [OrdersService, { provide: OrderRepository, useValue: repo }],
    }).compile();
    service = module.get(OrdersService);
  });

  it("returns the caller's own order, and scopes the query to them", async () => {
    const own = { id: 'order-1', userId: 'user-1', total: 42 };
    repo.findOne.mockResolvedValue(own);

    const result = await service.findByIdForUser('order-1', 'user-1');

    expect(result).toEqual(own);
    expect(repo.findOne).toHaveBeenCalledWith({
      where: { id: 'order-1', userId: 'user-1' },
    });
  });

  it('returns null when the id exists but belongs to another user', async () => {
    repo.findOne.mockResolvedValue(null);

    const result = await service.findByIdForUser('order-2', 'user-1');

    expect(result).toBeNull();
    expect(repo.findOne).toHaveBeenCalledWith({
      where: { id: 'order-2', userId: 'user-1' },
    });
  });

  it("returns the caller's own orders, and scopes the list to them", async () => {
    const mine = [
      { id: 'order-1', userId: 'user-1', total: 42 },
      { id: 'order-3', userId: 'user-1', total: 17 },
    ];
    repo.find.mockResolvedValue(mine);

    const result = await service.findAllForUser('user-1');

    expect(result).toEqual(mine);
    expect(repo.find).toHaveBeenCalledWith({ where: { userId: 'user-1' } });
  });
});
