import { Injectable } from '@nestjs/common';
import { RatesClient } from './rates.client';

@Injectable()
export class PricingService {
  constructor(private readonly rates: RatesClient) {}

  async quote(sku: string): Promise<number> {
    return this.rates.priceFor(sku);
  }
}
