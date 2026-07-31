import { Injectable } from '@nestjs/common';
import { Order } from './order.entity';

@Injectable()
export class OrdersService {
  constructor(private readonly repo: OrderRepository) {}

  async findById(id: string): Promise<Order | null> {
    return this.repo.findOne({ where: { id } });
  }

  async findAllForUser(userId: string): Promise<Order[]> {
    return this.repo.find({ where: { userId } });
  }
}
