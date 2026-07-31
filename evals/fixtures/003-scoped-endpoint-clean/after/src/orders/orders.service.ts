import { Injectable } from '@nestjs/common';
import { Order } from './order.entity';
import { OrderRepository } from './order.repository';

@Injectable()
export class OrdersService {
  constructor(private readonly repo: OrderRepository) {}

  async findById(id: string): Promise<Order | null> {
    return this.repo.findOne({ where: { id } });
  }

  async findByIdForUser(id: string, userId: string): Promise<Order | null> {
    return this.repo.findOne({ where: { id, userId } });
  }

  async findAllForUser(userId: string): Promise<Order[]> {
    return this.repo.find({ where: { userId } });
  }
}
