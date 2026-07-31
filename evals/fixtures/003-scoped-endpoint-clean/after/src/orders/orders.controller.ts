import { Controller, Get, NotFoundException, Param, Req, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { OrdersService } from './orders.service';
import { OrderResponseDto } from './dto/order-response.dto';
import { AuthedRequest } from '../auth/authed-request';

@Controller('orders')
export class OrdersController {
  constructor(private readonly orders: OrdersService) {}

  @UseGuards(JwtAuthGuard)
  @Get(':id')
  async getOrder(
    @Param('id') id: string,
    @Req() req: AuthedRequest,
  ): Promise<OrderResponseDto> {
    const order = await this.orders.findByIdForUser(id, req.user.id);
    if (!order) throw new NotFoundException();
    return OrderResponseDto.from(order);
  }

  @UseGuards(JwtAuthGuard)
  @Get()
  async listMyOrders(@Req() req: AuthedRequest): Promise<OrderResponseDto[]> {
    const orders = await this.orders.findAllForUser(req.user.id);
    return orders.map(OrderResponseDto.from);
  }
}
