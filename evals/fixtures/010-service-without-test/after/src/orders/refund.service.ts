import { Injectable, NotFoundException } from '@nestjs/common';
import { OrdersService } from './orders.service';
import { PaymentsClient } from '../payments/payments.client';

@Injectable()
export class RefundService {
  constructor(
    private readonly orders: OrdersService,
    private readonly payments: PaymentsClient,
  ) {}

  async refund(orderId: string, userId: string): Promise<void> {
    const order = await this.orders.findById(orderId);
    if (!order || order.userId !== userId) throw new NotFoundException();
    if (order.refundedAt) return;
    await this.payments.refund(order.paymentId, order.total);
  }
}
