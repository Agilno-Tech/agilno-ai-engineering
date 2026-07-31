import { Order } from '../order.entity';

export class OrderResponseDto {
  id: string;
  total: number;
  placedAt: string;

  static from(order: Order): OrderResponseDto {
    return { id: order.id, total: order.total, placedAt: order.placedAt.toISOString() };
  }
}
