export const medicinesNeeds = {
  prescription: "Prescription medicines",
  everyday: "Everyday medicines",
  cosmetics: "Cosmetics",
  personal_care: "Personal care",
} as const;

export type MedicinesNeed = keyof typeof medicinesNeeds;

export type MedicinesInterestEntry = {
  patient_id: string;
  city: string;
  needs: MedicinesNeed[];
  created_at: string;
  updated_at: string;
  patient: { name: string | null; phone: string | null } | null;
};
