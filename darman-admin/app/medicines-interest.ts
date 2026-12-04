export const medicinesNeeds = {
  prescription: "Prescription medicines",
  everyday: "Everyday medicines",
  cosmetics: "Cosmetics",
  personal_care: "Personal care",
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

export type MedicinesInterestEntry = {
  patient_id: string;
  city: string;
  needs: MedicinesNeed[];
  created_at: string;
  updated_at: string;
  patient: { name: string | null; phone: string | null } | null;
};
