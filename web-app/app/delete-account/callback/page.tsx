import type { Metadata } from "next";
import { DeleteCallback } from "@/components/DeleteCallback";

export const metadata: Metadata = {
  title: "Confirm account deletion",
  robots: { index: false, follow: false },
};

export default function DeleteAccountCallbackPage() {
  return (
    <div className="shell">
      <DeleteCallback />
    </div>
  );
}
