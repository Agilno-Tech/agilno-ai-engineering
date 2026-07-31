import { Test } from '@nestjs/testing';
import { NotFoundException } from '@nestjs/common';
import { OrdersController } from './orders.controller';
import { OrdersService } from './orders.service';
import { AuthedRequest } from '../auth/authed-request';

describe('OrdersController', () => {
  let controller: OrdersController;
  let orders: { findByIdForUser: jest.Mock; findAllForUser: jest.Mock };
  const req = { user: { id: 'user-1' } } as AuthedRequest;

  beforeEach(async () => {
    orders = { findByIdForUser: jest.fn(), findAllForUser: jest.fn() };
    const module = await Test.createTestingModule({
      controllers: [OrdersController],
      providers: [{ provide: OrdersService, useValue: orders }],
    }).compile();
    controller = module.get(OrdersController);
  });

  it('returns the order when it belongs to the caller', async () => {
    orders.findByIdForUser.mockResolvedValue({
      id: 'order-1',
      userId: 'user-1',
      total: 42,
      placedAt: new Date('2026-01-05T00:00:00Z'),
    });

    const result = await controller.getOrder('order-1', req);

    expect(result).toEqual({
      id: 'order-1',
      total: 42,
      placedAt: '2026-01-05T00:00:00.000Z',
    });
  });

  it('raises not found when the order does not belong to the caller', async () => {
    orders.findByIdForUser.mockResolvedValue(null);

    await expect(controller.getOrder('order-2', req)).rejects.toThrow(NotFoundException);
  });

  it("returns the caller's orders mapped into the response shape", async () => {
    orders.findAllForUser.mockResolvedValue([
      { id: 'order-1', userId: 'user-1', total: 42, placedAt: new Date('2026-01-05T00:00:00Z') },
      { id: 'order-2', userId: 'user-1', total: 17, placedAt: new Date('2026-01-06T00:00:00Z') },
    ]);

    const result = await controller.listMyOrders(req);

    expect(result).toEqual([
      { id: 'order-1', total: 42, placedAt: '2026-01-05T00:00:00.000Z' },
      { id: 'order-2', total: 17, placedAt: '2026-01-06T00:00:00.000Z' },
    ]);
  });
});
