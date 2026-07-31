import { OrderDraft } from './order-draft';

export function parseImportedOrder(raw: unknown): OrderDraft {
  return OrderDraft.parse(raw);
}
