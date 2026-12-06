import type { Metadata } from "next";
import "./globals.css";
import "./admin-v2.css";

export const metadata: Metadata = {
  title: "Darman Admin",
  description: "Darman platform administration workspace",
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
