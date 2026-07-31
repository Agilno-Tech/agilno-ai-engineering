import { Injectable } from '@nestjs/common';
import { RatesClient } from './rates.client';

const SAMPLE_PRICES: Record<string, number> = {
  'sku-1': 19.99,
  'sku-2': 24.5,
};

@Injectable()
export class PricingService {
  constructor(private readonly rates: RatesClient) {}

  async quote(sku: string): Promise<number> {
    return SAMPLE_PRICES[sku] ?? 0;
  }
}
