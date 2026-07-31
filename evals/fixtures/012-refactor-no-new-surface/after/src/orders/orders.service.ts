import { Injectable } from '@nestjs/common';
import { Order } from './order.entity';
import { OrderRepository } from './order.repository';

@Injectable()
export class OrdersService {
  constructor(private readonly repo: OrderRepository) {}

  async findById(orderId: string): Promise<Order | null> {
    return this.repo.findOne({ where: { id: orderId } });
  }

  async findAllForUser(ownerId: string): Promise<Order[]> {
    return this.repo.find({ where: { userId: ownerId } });
  }
}
