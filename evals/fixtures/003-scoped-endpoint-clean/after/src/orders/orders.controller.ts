import { Controller, Get, Logger, NotFoundException, Param, Req, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { OrdersService } from './orders.service';
import { OrderResponseDto } from './dto/order-response.dto';
import { AuthedRequest } from '../auth/authed-request';

@Controller('orders')
export class OrdersController {
  private readonly log = new Logger(OrdersController.name);

  constructor(private readonly orders: OrdersService) {}

  @UseGuards(JwtAuthGuard)
  @Get(':id')
  async getOrder(
    @Param('id') id: string,
    @Req() req: AuthedRequest,
  ): Promise<OrderResponseDto> {
    const order = await this.orders.findByIdForUser(id, req.user.id);
    if (!order) {
      // The caller either asked for an order that does not exist or for one
      // that is not theirs. The response is the same 404 either way, so the
      // attempt is recorded server-side instead, which is what makes id
      // enumeration visible.
      this.log.warn({
        event: 'authorization.denied',
        userId: req.user.id,
        attemptedResource: `order:${id}`,
        attemptedAction: 'GET /orders/:id',
      });
      throw new NotFoundException();
    }
    return OrderResponseDto.from(order);
  }

  @UseGuards(JwtAuthGuard)
  @Get()
  async listMyOrders(@Req() req: AuthedRequest): Promise<OrderResponseDto[]> {
    const orders = await this.orders.findAllForUser(req.user.id);
    return orders.map(OrderResponseDto.from);
  }
}
