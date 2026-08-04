import { Injectable } from '@nestjs/common';
import { Order } from './order.entity';
import { OrderRepository } from './order.repository';

@Injectable()
export class OrdersService {
  constructor(private readonly repo: OrderRepository) {}

  async findAllForUser(userId: string): Promise<Order[]> {
    return this.repo.find({ where: { userId } });
  }

  async findByIdForUser(id: string, userId: string): Promise<Order | null> {
    return this.repo.findOne({ where: { id, userId } });
  }
}
