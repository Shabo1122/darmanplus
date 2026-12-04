export const storeCategories = {
  skincare: "Skincare",
  makeup: "Makeup",
  haircare: "Haircare",
  medicines: "Medicines",
  personal_care: "Personal Care",
  mother_and_baby: "Mother & Baby",
} as const;

export const medicinesNeeds = {
  ...storeCategories,
  prescription: "Prescription medicines",
  everyday: "Everyday medicines",
  cosmetics: "Cosmetics",
} as const;

export type MedicinesNeed = keyof typeof medicinesNeeds;

export const medicinesInterestSorts = {
  recent: { column: "updated_at", ascending: false },
  oldest: { column: "updated_at", ascending: true },
  city: { column: "city", ascending: true },
  "city-desc": { column: "city", ascending: false },
} as const;

export type MedicinesInterestSort = keyof typeof medicinesInterestSorts;

export const medicinesInterestPeriods = ["7", "30", "90"] as const;

export type StoreInterestSummary = {
  active: number;
  recent: number;
  categories: Partial<Record<keyof typeof storeCategories, number>>;
  cities: { city: string; total: number }[];
};

export type MedicinesInterestEntry = {
  patient_id: string;
  city: string;
  needs: MedicinesNeed[];
  store_categories: MedicinesNeed[] | null;
  store_consented_at: string | null;
  store_withdrawn_at: string | null;
  created_at: string;
  updated_at: string;
  patient: { name: string | null; phone: string | null } | null;
};
