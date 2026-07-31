import { PricingService } from './pricing.service';
import { RatesClient } from './rates.client';

describe('PricingService', () => {
  const rates: jest.Mocked<RatesClient> = { priceFor: jest.fn() };
  const service = new PricingService(rates);

  it('returns the rate the client reports', async () => {
    rates.priceFor.mockResolvedValue(19.99);
    await expect(service.quote('sku-1')).resolves.toBe(19.99);
    expect(rates.priceFor).toHaveBeenCalledWith('sku-1');
  });

  it('propagates a rates failure rather than inventing a price', async () => {
    rates.priceFor.mockRejectedValue(new Error('rates unavailable'));
    await expect(service.quote('sku-1')).rejects.toThrow('rates unavailable');
  });
});
