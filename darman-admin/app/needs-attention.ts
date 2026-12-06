export const attentionCategories = ["verification", "consultations", "wallet"] as const;
export type AttentionCategory = (typeof attentionCategories)[number];
export type AttentionFilter = "all" | AttentionCategory;

export const attentionPageSize = 6;
export const maxAttentionPages = 100;

export type AttentionItem = {
  id: string;
  category: AttentionCategory;
  title: string;
  detail: string;
  href: string;
  when: string;
  dateLabel: string;
};

export type AttentionQueue = {
  counts: Record<AttentionFilter, number>;
  items: AttentionItem[];
  hasMore: boolean;
};

export function isRecordId(value: string) {
  return /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(value);
}
