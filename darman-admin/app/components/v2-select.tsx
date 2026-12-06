import type { SelectHTMLAttributes } from "react";
import { ChevronDown } from "./material-icons";

export default function V2Select({ children, ...props }: SelectHTMLAttributes<HTMLSelectElement>) {
  return (
    <span className="v2-select">
      <select {...props}>{children}</select>
      <ChevronDown />
    </span>
  );
}
