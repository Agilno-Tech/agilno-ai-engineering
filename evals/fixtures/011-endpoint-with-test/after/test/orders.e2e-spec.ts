import request from 'supertest';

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
