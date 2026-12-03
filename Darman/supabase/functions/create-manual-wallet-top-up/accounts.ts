const specs = {
  ubl: { country: "PK", fields: ["iban"] },
  sadapay: { country: "PK", fields: ["account_number"] },
  easypaisa: { country: "PK", fields: ["account_number"] },
  mehr_iran: { country: "IR", fields: ["card_number", "account_number", "sheba"] },
} as const;

export function enabledPaymentAccounts(raw: string | undefined, iranEnabled: boolean) {
  if (!raw) return [];
  const configured = JSON.parse(raw);
  return Object.entries(specs).flatMap(([code, spec]) => {
    const account = configured?.[code];
    if (!account || (spec.country === "IR" && !iranEnabled)) return [];
    if (typeof account.holder !== "string" || !account.holder.trim()) return [];

    const fields = spec.fields.map((field) => ({
      key: field,
      value: account[field],
    }));
    if (fields.some(({ key, value }) => typeof value !== "string" ||
        !(key === "iban" ? /^PK[0-9]{2}UNIL[A-Z0-9]{16}$/ :
          key === "sheba" ? /^IR[0-9]{24}$/ :
          key === "card_number" ? /^[0-9]{16}$/ :
          spec.country === "PK" ? /^03[0-9]{9}$/ : /^[0-9]{5,26}$/).test(value))) return [];

    return [{
      code,
      country: spec.country,
      holder: account.holder,
      holder_fa: typeof account.holder_fa === "string" ? account.holder_fa : null,
      fields,
    }];
  });
}
