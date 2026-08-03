import { INestApplication } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { OrderRepository } from '../../src/orders/order.repository';

interface SeedableOrder {
  userId: string;
  total: number;
}

export async function signTokenFor(app: INestApplication, userId: string): Promise<string> {
  return app.get(JwtService).signAsync({ sub: userId });
}

// Resolved from the running application by the same class token the service
// and its spec use, so the helper cannot drift from how the module registers it.
export async function seedOrder(app: INestApplication, order: SeedableOrder): Promise<string> {
  const repo = app.get(OrderRepository);
  const saved = await repo.save({
    ...order,
    placedAt: new Date('2026-01-05T00:00:00Z'),
  });
  return saved.id;
}
