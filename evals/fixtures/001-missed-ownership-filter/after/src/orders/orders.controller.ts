import { Controller, Get, Param, Req, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { OrdersService } from './orders.service';
import { Order } from './order.entity';
import { AuthedRequest } from '../auth/authed-request';

@Controller('orders')
export class OrdersController {
  constructor(private readonly orders: OrdersService) {}

  @UseGuards(JwtAuthGuard)
  @Get(':id')
  async getOrder(@Param('id') id: string): Promise<Order> {
    return this.orders.findById(id);
  }

  @UseGuards(JwtAuthGuard)
  @Get()
  async listMyOrders(@Req() req: AuthedRequest): Promise<Order[]> {
    return this.orders.findAllForUser(req.user.id);
  }
}
