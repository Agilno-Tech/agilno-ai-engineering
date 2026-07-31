import { OrderDraft } from './order-draft';

export function parseImportedOrder(raw: unknown): OrderDraft {
  // @ts-ignore
  const draft = raw as any;
  draft.total = Number(draft.total);
  return draft;
}
