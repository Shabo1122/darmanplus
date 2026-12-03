export const paymentMethods = {
  ubl: { title: "UBL", country: "Pakistan", fields: ["iban"] },
  sadapay: { title: "SadaPay", country: "Pakistan", fields: ["account_number"] },
  easypaisa: { title: "Easypaisa", country: "Pakistan", fields: ["account_number"] },
  mehr_iran: { title: "Bank Mehr Iran", country: "Iran", fields: ["card_number", "account_number", "sheba"] },
} as const;

export const accountFieldLabels = {
  iban: "IBAN",
  account_number: "Account number",
  card_number: "Card number",
  sheba: "Sheba",
} as const;

export type PaymentMethod = keyof typeof paymentMethods;
export type PaymentAccount = {
  code: PaymentMethod;
  holder: string;
  holder_fa: string;
  iban: string;
  account_number: string;
  card_number: string;
  sheba: string;
  enabled: boolean;
  updated_at: string;
  logo_url: string | null;
};
