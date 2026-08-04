import { Injectable } from '@nestjs/common';
import { Order } from './order.entity';
import { OrderRepository } from './order.repository';

@Injectable()
export class OrdersService {
  constructor(private readonly repo: OrderRepository) {}

  async findAllForUser(userId: string): Promise<Order[]> {
    return this.repo.find({ where: { userId } });
  }

  async cancelForUser(id: string, userId: string): Promise<Order | null> {
    const order = await this.repo.findOne({ where: { id, userId } });
    if (!order || order.status !== 'pending') {
      return null;
    }
    order.status = 'cancelled';
    return this.repo.save(order);
  }
}
