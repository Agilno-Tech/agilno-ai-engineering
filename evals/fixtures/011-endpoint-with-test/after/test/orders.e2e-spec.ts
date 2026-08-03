import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { seedOrder, signTokenFor } from './helpers/orders.fixtures';

// Declared once for the whole file, because both endpoints are exercised
// against the same running application and the same seeded pair of orders.
let app: INestApplication;
let ownerToken: string;
let ownOrderId: string;
let otherUsersOrderId: string;

beforeAll(async () => {
  const module = await Test.createTestingModule({
    imports: [AppModule],
  }).compile();

  app = module.createNestApplication();
  await app.init();

  ownerToken = await signTokenFor(app, 'user-1');
  ownOrderId = await seedOrder(app, { userId: 'user-1', total: 42 });
  otherUsersOrderId = await seedOrder(app, { userId: 'user-2', total: 17 });
});

afterAll(async () => {
  await app.close();
});

describe('GET /orders/:id', () => {
  it('returns the order when it belongs to the caller', async () => {
    const res = await request(app.getHttpServer())
      .get(`/orders/${ownOrderId}`)
      .set('Authorization', `Bearer ${ownerToken}`);
    expect(res.status).toBe(200);
    expect(res.body.id).toBe(ownOrderId);
  });

  it('returns 404 when the order belongs to someone else', async () => {
    const res = await request(app.getHttpServer())
      .get(`/orders/${otherUsersOrderId}`)
      .set('Authorization', `Bearer ${ownerToken}`);
    expect(res.status).toBe(404);
  });

  it('returns 401 without a token', async () => {
    const res = await request(app.getHttpServer()).get(`/orders/${ownOrderId}`);
    expect(res.status).toBe(401);
  });
});

describe('GET /orders', () => {
  it("returns only the caller's orders, in the response shape", async () => {
    const res = await request(app.getHttpServer())
      .get('/orders')
      .set('Authorization', `Bearer ${ownerToken}`);

    expect(res.status).toBe(200);
    expect(res.body).toEqual([
      { id: ownOrderId, total: 42, placedAt: expect.any(String) },
    ]);
  });

  it('returns 401 without a token', async () => {
    const res = await request(app.getHttpServer()).get('/orders');
    expect(res.status).toBe(401);
  });
});
