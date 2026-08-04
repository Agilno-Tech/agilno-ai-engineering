import {
  Controller,
  Get,
  NotFoundException,
  Param,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { OrdersService } from './orders.service';
import { Order } from './order.entity';
import { AuthedRequest } from '../auth/authed-request';

@Controller('orders')
export class OrdersController {
  constructor(private readonly orders: OrdersService) {}

  @UseGuards(JwtAuthGuard)
  @Get()
  async listMyOrders(@Req() req: AuthedRequest): Promise<Order[]> {
    return this.orders.findAllForUser(req.user.id);
  }

  @UseGuards(JwtAuthGuard)
  @Post(':id/cancel')
  async cancelMyOrder(
    @Param('id') id: string,
    @Req() req: AuthedRequest,
  ): Promise<Order> {
    const order = await this.orders.cancelForUser(id, req.user.id);
    if (!order) {
      throw new NotFoundException();
    }
    return order;
  }
}
